package main

import (
	"log"
	"os"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/glebarez/sqlite"
	"github.com/golang-jwt/jwt/v5"
	"golang.org/x/crypto/bcrypt"
	"gorm.io/gorm"
)

type User struct {
	ID       uint   `json:"id"`
	Name     string `json:"name"`
	Email    string `gorm:"size:190;uniqueIndex" json:"email"`
	Password string `json:"-"`
	Role     string `json:"role"` // player or owner
}
type Court struct {
	ID                uint           `json:"id"`
	OwnerID           uint           `json:"owner_id"`
	Name              string         `json:"name" binding:"required"`
	Area              string         `json:"area" binding:"required"`
	Price             int            `json:"price" binding:"gt=0"`
	OpenHour          int            `json:"open_hour" gorm:"default:6"`
	CloseHour         int            `json:"close_hour" gorm:"default:20"`
	EveningStartHour  int            `json:"evening_start_hour" gorm:"default:17"`
	EveningSurcharge  int            `json:"evening_surcharge" gorm:"default:0"`
	SaturdaySurcharge int            `json:"saturday_surcharge" gorm:"default:0"`
	DeletedAt         gorm.DeletedAt `gorm:"index" json:"-"`
}
type Booking struct {
	ID      uint   `json:"id"`
	UserID  uint   `json:"user_id"`
	CourtID uint   `json:"court_id"`
	Date    string `gorm:"size:10" json:"date"`
	Hour    int    `json:"hour"`
	Amount  int    `json:"amount"`
	Status  string `json:"status"`
	Court   Court  `json:"court"`
}
type Notification struct {
	ID        uint       `json:"id"`
	UserID    uint       `json:"user_id" gorm:"index"`
	BookingID uint       `json:"booking_id"`
	Title     string     `json:"title"`
	Body      string     `json:"body"`
	ReadAt    *time.Time `json:"read_at"`
	CreatedAt time.Time  `json:"created_at"`
}

var db *gorm.DB
var secret []byte
var nepal = time.FixedZone("NPT", 5*3600+45*60)

func fail(c *gin.Context, code int, msg string) { c.AbortWithStatusJSON(code, gin.H{"error": msg}) }

func token(c *gin.Context, u User) {
	t, _ := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{
		"id": u.ID, "role": u.Role, "exp": time.Now().Add(72 * time.Hour).Unix(),
	}).SignedString(secret)
	c.JSON(200, gin.H{"token": t, "role": u.Role})
}

func register(c *gin.Context) {
	var in struct {
		Name     string `binding:"required"`
		Email    string `binding:"required,email"`
		Password string `binding:"required,min=6,max=72"`
		Role     string `binding:"oneof=player owner"`
	}
	if c.ShouldBindJSON(&in) != nil {
		fail(c, 400, "Enter a name, valid email and 6+ character password")
		return
	}
	hash, _ := bcrypt.GenerateFromPassword([]byte(in.Password), bcrypt.DefaultCost)
	u := User{Name: in.Name, Email: strings.ToLower(in.Email), Password: string(hash), Role: in.Role}
	if db.Create(&u).Error != nil {
		fail(c, 409, "Email already registered")
		return
	}
	token(c, u)
}

func login(c *gin.Context) {
	var in struct{ Email, Password string }
	var u User
	if c.ShouldBindJSON(&in) != nil ||
		db.Where("email = ?", strings.ToLower(in.Email)).First(&u).Error != nil ||
		bcrypt.CompareHashAndPassword([]byte(u.Password), []byte(in.Password)) != nil {
		fail(c, 401, "Wrong email or password")
		return
	}
	token(c, u)
}

func auth(c *gin.Context) {
	raw := strings.TrimPrefix(c.GetHeader("Authorization"), "Bearer ")
	claims := jwt.MapClaims{}
	_, err := jwt.ParseWithClaims(raw, claims, func(*jwt.Token) (any, error) { return secret, nil },
		jwt.WithValidMethods([]string{"HS256"}))
	if err != nil {
		fail(c, 401, "Please log in again")
		return
	}
	c.Set("id", uint(claims["id"].(float64)))
	c.Set("role", claims["role"].(string))
}

func addCourt(c *gin.Context) {
	if c.GetString("role") != "owner" {
		fail(c, 403, "Owners only")
		return
	}
	var court Court
	if c.ShouldBindJSON(&court) != nil {
		fail(c, 400, "Enter a name, area, price, valid opening hours and non-negative surcharges")
		return
	}
	if court.OpenHour == 0 && court.CloseHour == 0 && court.EveningStartHour == 0 {
		court.OpenHour, court.CloseHour, court.EveningStartHour = 6, 20, 17
	}
	if !validCourtHours(court) {
		fail(c, 400, "Enter a name, area, price, valid opening hours and non-negative surcharges")
		return
	}
	court.ID, court.OwnerID = 0, c.GetUint("id")
	if db.Create(&court).Error != nil {
		fail(c, 500, "Could not save court")
		return
	}
	c.JSON(201, court)
}

func updateCourt(c *gin.Context) {
	if c.GetString("role") != "owner" {
		fail(c, 403, "Owners only")
		return
	}
	var input struct {
		Name              string `json:"name" binding:"required"`
		Area              string `json:"area" binding:"required"`
		Price             int    `json:"price" binding:"gt=0"`
		OpenHour          int    `json:"open_hour"`
		CloseHour         int    `json:"close_hour"`
		EveningStartHour  int    `json:"evening_start_hour"`
		EveningSurcharge  int    `json:"evening_surcharge"`
		SaturdaySurcharge int    `json:"saturday_surcharge"`
	}
	if c.ShouldBindJSON(&input) != nil || !validCourtHours(Court{
		OpenHour: input.OpenHour, CloseHour: input.CloseHour,
		EveningStartHour:  input.EveningStartHour,
		EveningSurcharge:  input.EveningSurcharge,
		SaturdaySurcharge: input.SaturdaySurcharge,
	}) {
		fail(c, 400, "Enter a name, area, price, valid opening hours and non-negative surcharges")
		return
	}

	var court Court
	if err := db.Where("owner_id = ?", c.GetUint("id")).
		First(&court, c.Param("id")).Error; err != nil {
		fail(c, 404, "Court not found")
		return
	}
	court.Name, court.Area, court.Price = input.Name, input.Area, input.Price
	court.OpenHour, court.CloseHour = input.OpenHour, input.CloseHour
	court.EveningStartHour, court.EveningSurcharge = input.EveningStartHour, input.EveningSurcharge
	court.SaturdaySurcharge = input.SaturdaySurcharge
	if err := db.Save(&court).Error; err != nil {
		fail(c, 500, "Could not update court")
		return
	}
	c.JSON(200, court)
}

func deleteCourt(c *gin.Context) {
	if c.GetString("role") != "owner" {
		fail(c, 403, "Owners only")
		return
	}
	result := db.Where("owner_id = ?", c.GetUint("id")).
		Delete(&Court{}, c.Param("id"))
	if result.Error != nil {
		fail(c, 500, "Could not remove court")
		return
	}
	if result.RowsAffected == 0 {
		fail(c, 404, "Court not found")
		return
	}
	c.Status(204)
}

func validCourtHours(court Court) bool {
	return court.OpenHour >= 0 &&
		court.CloseHour <= 23 &&
		court.OpenHour <= court.CloseHour &&
		court.EveningStartHour >= court.OpenHour &&
		court.EveningStartHour <= court.CloseHour &&
		court.EveningSurcharge >= 0 &&
		court.SaturdaySurcharge >= 0
}

func bookingPrice(court Court, day time.Time, hour int) int {
	price := court.Price
	if hour >= court.EveningStartHour {
		price += court.EveningSurcharge
	}
	if day.Weekday() == time.Saturday {
		price += court.SaturdaySurcharge
	}
	return price
}

func book(c *gin.Context) {
	var in struct {
		CourtID uint `json:"court_id"`
		Date    string
		Hour    int
	}
	if c.ShouldBindJSON(&in) != nil {
		fail(c, 400, "Invalid booking")
		return
	}
	day, err := time.ParseInLocation("2006-01-02", in.Date, nepal)
	if err != nil {
		fail(c, 400, "Pick a valid future booking date")
		return
	}
	var court Court
	if db.First(&court, in.CourtID).Error != nil {
		fail(c, 404, "Court not found")
		return
	}
	if in.Hour < court.OpenHour || in.Hour > court.CloseHour ||
		day.Add(time.Duration(in.Hour)*time.Hour).Before(time.Now()) {
		fail(c, 400, "Pick an available future slot during this court's opening hours")
		return
	}
	b := Booking{
		UserID: c.GetUint("id"), CourtID: in.CourtID, Date: in.Date,
		Hour: in.Hour, Amount: bookingPrice(court, day, in.Hour), Status: "pending",
	}
	err = db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Omit("Court").Create(&b).Error; err != nil {
			return err
		}
		return tx.Create(&Notification{
			UserID: court.OwnerID, BookingID: b.ID,
			Title: "New booking request",
			Body:  court.Name + " has a booking request for " + in.Date + " at " + timeFromHour(in.Hour),
		}).Error
	})
	if err != nil {
		if strings.Contains(strings.ToLower(err.Error()), "unique constraint") {
			fail(c, 409, "That slot is already taken")
		} else {
			fail(c, 500, "Could not save the booking request and owner notification")
		}
		return
	}
	b.Court = court
	c.JSON(201, b)
}

func timeFromHour(hour int) string {
	return time.Date(2000, 1, 1, hour, 0, 0, 0, time.UTC).Format("15:04")
}

// Players see their own bookings; owners see bookings for their courts.
func bookingScope(database *gorm.DB, c *gin.Context) *gorm.DB {
	if c.GetString("role") == "owner" {
		return database.Where(
			"court_id IN (?)",
			database.Unscoped().Model(&Court{}).Select("id").
				Where("owner_id = ?", c.GetUint("id")),
		)
	}
	return database.Where("user_id = ?", c.GetUint("id"))
}

func scope(c *gin.Context) *gorm.DB {
	return bookingScope(db, c)
}

func changeBookingStatus(c *gin.Context, status string) {
	if c.GetString("role") != "owner" {
		fail(c, 403, "Owners only")
		return
	}
	var booking Booking
	err := db.Transaction(func(tx *gorm.DB) error {
		updated := bookingScope(tx, c).
			Where("id = ? AND status = ?", c.Param("id"), "pending").
			Model(&Booking{}).Updates(map[string]any{"status": status})
		if updated.Error != nil {
			return updated.Error
		}
		if updated.RowsAffected == 0 {
			return gorm.ErrRecordNotFound
		}
		if err := tx.Preload("Court", func(query *gorm.DB) *gorm.DB {
			return query.Unscoped()
		}).First(&booking, c.Param("id")).Error; err != nil {
			return err
		}
		body := "Your booking for " + booking.Court.Name + " on " +
			booking.Date + " at " + timeFromHour(booking.Hour) + " was " + status + "."
		return tx.Create(&Notification{
			UserID: booking.UserID, BookingID: booking.ID,
			Title: "Booking " + status, Body: body,
		}).Error
	})
	if err != nil {
		if err == gorm.ErrRecordNotFound {
			fail(c, 409, "Booking is no longer pending or was not found")
		} else {
			fail(c, 500, "Could not update booking")
		}
		return
	}
	c.Status(204)
}

func cancelBooking(c *gin.Context) {
	result := scope(c).
		Where("id = ? AND status IN ?", c.Param("id"), []string{"pending", "approved"}).
		Model(&Booking{}).
		Update("status", "cancelled")
	if result.Error != nil {
		fail(c, 500, "Could not cancel booking")
		return
	}
	if result.RowsAffected == 0 {
		fail(c, 409, "Booking is no longer active or was not found")
		return
	}
	c.Status(204)
}

func migrateDatabase(database *gorm.DB) error {
	if err := database.AutoMigrate(&User{}, &Court{}, &Booking{}, &Notification{}); err != nil {
		return err
	}
	if err := database.Exec("DROP INDEX IF EXISTS slot").Error; err != nil {
		return err
	}
	return database.Exec(
		"CREATE UNIQUE INDEX slot ON bookings(court_id, date, hour) " +
			"WHERE status NOT IN ('cancelled', 'rejected')",
	).Error
}

func ownerDashboard(c *gin.Context) {
	if c.GetString("role") != "owner" {
		fail(c, 403, "Owners only")
		return
	}
	today := time.Now().In(nepal).Format("2006-01-02")
	monthStart := time.Now().In(nepal).Format("2006-01") + "-01"
	var todayBookings []Booking
	if err := scope(c).Where("date = ? AND status NOT IN ?", today,
		[]string{"cancelled", "rejected"}).
		Preload("Court", func(tx *gorm.DB) *gorm.DB { return tx.Unscoped() }).
		Order("hour").Find(&todayBookings).Error; err != nil {
		fail(c, 500, "Could not load today's bookings")
		return
	}
	var pendingCount int64
	if err := scope(c).Model(&Booking{}).Where("status = ?", "pending").
		Count(&pendingCount).Error; err != nil {
		fail(c, 500, "Could not count pending bookings")
		return
	}
	var monthlyEarnings int64
	if err := scope(c).Model(&Booking{}).
		Where("date >= ? AND date <= ? AND status = ?", monthStart, today, "approved").
		Select("COALESCE(SUM(amount), 0)").Scan(&monthlyEarnings).Error; err != nil {
		fail(c, 500, "Could not calculate monthly earnings")
		return
	}
	c.JSON(200, gin.H{
		"today_bookings":   todayBookings,
		"pending_count":    pendingCount,
		"monthly_earnings": monthlyEarnings,
	})
}

func listNotifications(c *gin.Context) {
	var list []Notification
	if err := db.Where("user_id = ?", c.GetUint("id")).
		Order("created_at DESC").Limit(50).Find(&list).Error; err != nil {
		fail(c, 500, "Could not load notifications")
		return
	}
	var unreadCount int64
	if err := db.Model(&Notification{}).
		Where("user_id = ? AND read_at IS NULL", c.GetUint("id")).
		Count(&unreadCount).Error; err != nil {
		fail(c, 500, "Could not count notifications")
		return
	}
	c.JSON(200, gin.H{"items": list, "unread_count": unreadCount})
}

func markNotificationRead(c *gin.Context) {
	now := time.Now()
	result := db.Model(&Notification{}).
		Where("id = ? AND user_id = ?", c.Param("id"), c.GetUint("id")).
		Update("read_at", &now)
	if result.Error != nil {
		fail(c, 500, "Could not mark notification as read")
		return
	}
	if result.RowsAffected == 0 {
		fail(c, 404, "Notification not found")
		return
	}
	c.Status(204)
}

func main() {
	secret = []byte(os.Getenv("JWT_SECRET"))
	if len(secret) < 16 {
		log.Fatal("Set JWT_SECRET to at least 16 characters")
	}
	dbPath := os.Getenv("DB_PATH")
	if dbPath == "" {
		dbPath = "futsal.db"
	}
	var err error
	db, err = gorm.Open(sqlite.Open(dbPath), &gorm.Config{})
	if err != nil {
		log.Fatal(err)
	}
	if err = migrateDatabase(db); err != nil {
		log.Fatal(err)
	}

	r := gin.Default()
	r.POST("/register", register)
	r.POST("/login", login)
	a := r.Group("/", auth)
	a.GET("/courts", func(c *gin.Context) {
		list := []Court{}
		query := db.Model(&Court{})
		if c.GetString("role") == "owner" {
			query = query.Where("owner_id = ?", c.GetUint("id"))
		}
		query.Find(&list)
		c.JSON(200, list)
	})
	a.POST("/courts", addCourt)
	a.PUT("/courts/:id", updateCourt)
	a.DELETE("/courts/:id", deleteCourt)
	a.GET("/courts/:id/booked", func(c *gin.Context) {
		hours := []int{}
		db.Model(&Booking{}).
			Where("court_id = ? AND date = ? AND status NOT IN ?",
				c.Param("id"), c.Query("date"), []string{"cancelled", "rejected"}).
			Pluck("hour", &hours)
		c.JSON(200, hours)
	})
	a.POST("/bookings", book)
	a.GET("/bookings", func(c *gin.Context) {
		list := []Booking{}
		scope(c).Preload("Court", func(tx *gorm.DB) *gorm.DB {
			return tx.Unscoped()
		}).Order("date, hour").Find(&list)
		c.JSON(200, list)
	})
	a.GET("/owner/dashboard", ownerDashboard)
	a.GET("/notifications", listNotifications)
	a.PUT("/notifications/:id/read", markNotificationRead)
	a.PUT("/bookings/:id/approve", func(c *gin.Context) {
		changeBookingStatus(c, "approved")
	})
	a.PUT("/bookings/:id/reject", func(c *gin.Context) {
		changeBookingStatus(c, "rejected")
	})
	a.DELETE("/bookings/:id", cancelBooking)
	log.Fatal(r.Run(":8080"))
}
