package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/glebarez/sqlite"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

func TestSQLiteRejectsDuplicateBookingSlot(t *testing.T) {
	db, err := gorm.Open(
		sqlite.Open(filepath.Join(t.TempDir(), "test.db")),
		&gorm.Config{Logger: logger.Default.LogMode(logger.Silent)},
	)
	if err != nil {
		t.Fatal(err)
	}
	sqlDB, err := db.DB()
	if err != nil {
		t.Fatal(err)
	}
	defer sqlDB.Close()

	if err := db.AutoMigrate(&User{}, &Court{}, &Booking{}); err != nil {
		t.Fatal(err)
	}
	if err := db.Exec(
		"CREATE UNIQUE INDEX slot ON bookings(court_id, date, hour)",
	).Error; err != nil {
		t.Fatal(err)
	}
	if err := migrateDatabase(db); err != nil {
		t.Fatal(err)
	}

	owner := User{Name: "Court Owner", Email: "owner@example.com", Password: "hash", Role: "owner"}
	if err := db.Create(&owner).Error; err != nil {
		t.Fatal(err)
	}
	court := Court{OwnerID: owner.ID, Name: "Test Court", Area: "Test Area", Price: 1000}
	if err := db.Create(&court).Error; err != nil {
		t.Fatal(err)
	}

	booking := Booking{UserID: owner.ID, CourtID: court.ID, Date: "2030-01-01", Hour: 10, Status: "pending"}
	if err := db.Omit("Court").Create(&booking).Error; err != nil {
		t.Fatal(err)
	}
	duplicate := Booking{UserID: owner.ID, CourtID: court.ID, Date: booking.Date, Hour: booking.Hour, Status: "pending"}
	if err := db.Omit("Court").Create(&duplicate).Error; err == nil {
		t.Fatal("expected unique booking slot constraint to reject duplicate")
	}

	if err := db.Model(&booking).Update("status", "cancelled").Error; err != nil {
		t.Fatal(err)
	}
	reusedAfterCancel := Booking{
		UserID: owner.ID, CourtID: court.ID, Date: booking.Date,
		Hour: booking.Hour, Status: "pending",
	}
	if err := db.Omit("Court").Create(&reusedAfterCancel).Error; err != nil {
		t.Fatalf("expected cancelled slot to be bookable again: %v", err)
	}
	if err := db.Model(&reusedAfterCancel).Update("status", "rejected").Error; err != nil {
		t.Fatal(err)
	}
	reusedAfterReject := Booking{
		UserID: owner.ID, CourtID: court.ID, Date: booking.Date,
		Hour: booking.Hour, Status: "pending",
	}
	if err := db.Omit("Court").Create(&reusedAfterReject).Error; err != nil {
		t.Fatalf("expected rejected slot to be bookable again: %v", err)
	}

	var historyCount int64
	if err := db.Model(&Booking{}).Where("court_id = ?", court.ID).Count(&historyCount).Error; err != nil {
		t.Fatal(err)
	}
	if historyCount != 3 {
		t.Fatalf("expected all three booking records in history, got %d", historyCount)
	}
}

func TestCourtUpdateAndRemovalPreserveBookingHistory(t *testing.T) {
	testDB, err := gorm.Open(
		sqlite.Open(filepath.Join(t.TempDir(), "test.db")),
		&gorm.Config{Logger: logger.Default.LogMode(logger.Silent)},
	)
	if err != nil {
		t.Fatal(err)
	}
	sqlDB, err := testDB.DB()
	if err != nil {
		t.Fatal(err)
	}
	defer sqlDB.Close()
	if err := migrateDatabase(testDB); err != nil {
		t.Fatal(err)
	}

	owner := User{Name: "Court Owner", Email: "owner@example.com", Password: "hash", Role: "owner"}
	if err := testDB.Create(&owner).Error; err != nil {
		t.Fatal(err)
	}
	court := Court{OwnerID: owner.ID, Name: "Test Court", Area: "Test Area", Price: 1000}
	if err := testDB.Create(&court).Error; err != nil {
		t.Fatal(err)
	}
	booking := Booking{UserID: owner.ID, CourtID: court.ID, Date: "2030-01-01", Hour: 10, Status: "approved"}
	if err := testDB.Omit("Court").Create(&booking).Error; err != nil {
		t.Fatal(err)
	}

	previousDB := db
	previousMode := gin.Mode()
	db = testDB
	gin.SetMode(gin.TestMode)
	t.Cleanup(func() {
		db = previousDB
		gin.SetMode(previousMode)
	})

	router := gin.New()
	ownerSession := func(c *gin.Context) {
		c.Set("id", owner.ID)
		c.Set("role", "owner")
	}
	router.PUT("/courts/:id", ownerSession, updateCourt)
	router.DELETE("/courts/:id", ownerSession, deleteCourt)

	updateBody, err := json.Marshal(map[string]any{
		"name":  "Updated Court",
		"area":  "New Area",
		"price": 1500,
	})
	if err != nil {
		t.Fatal(err)
	}
	updateResponse := httptest.NewRecorder()
	router.ServeHTTP(
		updateResponse,
		httptest.NewRequest(http.MethodPut, fmt.Sprintf("/courts/%d", court.ID), bytes.NewReader(updateBody)),
	)
	if updateResponse.Code != http.StatusOK {
		t.Fatalf("expected court update to succeed, got %d: %s", updateResponse.Code, updateResponse.Body.String())
	}

	var updated Court
	if err := testDB.First(&updated, court.ID).Error; err != nil {
		t.Fatal(err)
	}
	if updated.Name != "Updated Court" || updated.Price != 1500 {
		t.Fatalf("court update was not persisted: %#v", updated)
	}

	deleteResponse := httptest.NewRecorder()
	router.ServeHTTP(
		deleteResponse,
		httptest.NewRequest(http.MethodDelete, fmt.Sprintf("/courts/%d", court.ID), nil),
	)
	if deleteResponse.Code != http.StatusNoContent {
		t.Fatalf("expected court removal to succeed, got %d: %s", deleteResponse.Code, deleteResponse.Body.String())
	}

	var visibleCourt Court
	if err := testDB.First(&visibleCourt, court.ID).Error; err == nil {
		t.Fatal("expected removed court to be hidden from regular court queries")
	}
	var history Booking
	if err := testDB.Unscoped().Preload("Court", func(tx *gorm.DB) *gorm.DB {
		return tx.Unscoped()
	}).First(&history, booking.ID).Error; err != nil {
		t.Fatal(err)
	}
	if history.Status != "approved" || history.Court.Name != "Updated Court" {
		t.Fatalf("expected booking and court details preserved in history, got %#v", history)
	}
}

func TestRejectAndCancelKeepHistoryAndReleaseSlot(t *testing.T) {
	testDB, err := gorm.Open(
		sqlite.Open(filepath.Join(t.TempDir(), "test.db")),
		&gorm.Config{Logger: logger.Default.LogMode(logger.Silent)},
	)
	if err != nil {
		t.Fatal(err)
	}
	sqlDB, err := testDB.DB()
	if err != nil {
		t.Fatal(err)
	}
	defer sqlDB.Close()
	if err := migrateDatabase(testDB); err != nil {
		t.Fatal(err)
	}

	owner := User{Name: "Court Owner", Email: "owner@example.com", Password: "hash", Role: "owner"}
	if err := testDB.Create(&owner).Error; err != nil {
		t.Fatal(err)
	}
	court := Court{OwnerID: owner.ID, Name: "Test Court", Area: "Test Area", Price: 1000}
	if err := testDB.Create(&court).Error; err != nil {
		t.Fatal(err)
	}

	previousDB := db
	previousMode := gin.Mode()
	db = testDB
	gin.SetMode(gin.TestMode)
	t.Cleanup(func() {
		db = previousDB
		gin.SetMode(previousMode)
	})
	router := gin.New()
	ownerSession := func(c *gin.Context) {
		c.Set("id", owner.ID)
		c.Set("role", "owner")
	}
	router.PUT("/bookings/:id/reject", ownerSession, func(c *gin.Context) {
		changeBookingStatus(c, "rejected")
	})
	router.PUT("/bookings/:id/approve", ownerSession, func(c *gin.Context) {
		changeBookingStatus(c, "approved")
	})
	router.DELETE("/bookings/:id", ownerSession, cancelBooking)

	first := Booking{UserID: owner.ID, CourtID: court.ID, Date: "2030-01-01", Hour: 10, Status: "pending"}
	if err := testDB.Omit("Court").Create(&first).Error; err != nil {
		t.Fatal(err)
	}
	rejectResponse := httptest.NewRecorder()
	router.ServeHTTP(
		rejectResponse,
		httptest.NewRequest(http.MethodPut, fmt.Sprintf("/bookings/%d/reject", first.ID), nil),
	)
	if rejectResponse.Code != http.StatusNoContent {
		t.Fatalf("expected reject to succeed, got %d: %s", rejectResponse.Code, rejectResponse.Body.String())
	}
	approveResponse := httptest.NewRecorder()
	router.ServeHTTP(
		approveResponse,
		httptest.NewRequest(http.MethodPut, fmt.Sprintf("/bookings/%d/approve", first.ID), nil),
	)
	if approveResponse.Code != http.StatusConflict {
		t.Fatalf("expected rejected booking to stay final, got %d", approveResponse.Code)
	}

	second := Booking{UserID: owner.ID, CourtID: court.ID, Date: first.Date, Hour: first.Hour, Status: "pending"}
	if err := testDB.Omit("Court").Create(&second).Error; err != nil {
		t.Fatalf("expected rejected slot to be bookable again: %v", err)
	}
	cancelResponse := httptest.NewRecorder()
	router.ServeHTTP(
		cancelResponse,
		httptest.NewRequest(http.MethodDelete, fmt.Sprintf("/bookings/%d", second.ID), nil),
	)
	if cancelResponse.Code != http.StatusNoContent {
		t.Fatalf("expected cancel to succeed, got %d: %s", cancelResponse.Code, cancelResponse.Body.String())
	}

	third := Booking{UserID: owner.ID, CourtID: court.ID, Date: first.Date, Hour: first.Hour, Status: "pending"}
	if err := testDB.Omit("Court").Create(&third).Error; err != nil {
		t.Fatalf("expected cancelled slot to be bookable again: %v", err)
	}
	var history []Booking
	if err := testDB.Order("id").Find(&history).Error; err != nil {
		t.Fatal(err)
	}
	if len(history) != 3 ||
		history[0].Status != "rejected" ||
		history[1].Status != "cancelled" ||
		history[2].Status != "pending" {
		t.Fatalf("expected rejected, cancelled, and active history, got %#v", history)
	}
}
