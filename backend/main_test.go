package main

import (
	"path/filepath"
	"testing"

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
}
