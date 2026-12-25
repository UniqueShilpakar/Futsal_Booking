package main

import (
	"log"
	"os"
	"strconv"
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
	ID      uint   `json:"id"`
	OwnerID uint   `json:"owner_id"`
	Name    string `json:"name" binding:"required"`
	Area    string `json:"area" binding:"required"`
	Price   int    `json:"price" binding:"gt=0"`
}
type Booking struct {
	ID      uint   `json:"id"`
	UserID  uint   `json:"user_id"`
	CourtID uint   `gorm:"uniqueIndex:slot" json:"court_id"`
	Date    string `gorm:"size:10;uniqueIndex:slot" json:"date"`
	Hour    int    `gorm:"uniqueIndex:slot" json:"hour"`
	Status  string `json:"status"`
	Court   Court  `json:"court"`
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
	var court Court
	if c.GetString("role") != "owner" {
		fail(c, 403, "Owners only")
		return
	}
	if c.ShouldBindJSON(&court) != nil {
		fail(c, 400, "Name, area and price are required")
		return
	}
	court.ID, court.OwnerID = 0, c.GetUint("id")
	if db.Create(&court).Error != nil {
		fail(c, 500, "Could not save court")
		return
	}
	c.JSON(201, court)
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
	if err != nil || in.Hour < 6 || in.Hour > 20 || day.Add(time.Duration(in.Hour)*time.Hour).Before(time.Now()) {
		fail(c, 400, "Pick a future slot between 6:00 and 20:00")
		return
	}
	if db.First(&Court{}, in.CourtID).Error != nil {
		fail(c, 404, "Court not found")
		return
	}
	b := Booking{UserID: c.GetUint("id"), CourtID: in.CourtID, Date: in.Date, Hour: in.Hour, Status: "pending"}
	// The unique index "slot" rejects a double booking, even for simultaneous requests.
	if db.Omit("Court").Create(&b).Error != nil {
		fail(c, 409, "That slot is already taken")
		return
	}
	c.JSON(201, b)
}

// Players see their own bookings; owners see bookings for their courts.
func scope(c *gin.Context) *gorm.DB {
	if c.GetString("role") == "owner" {
		return db.Where("court_id IN (?)", db.Model(&Court{}).Select("id").Where("owner_id = ?", c.GetUint("id")))
	}
	return db.Where("user_id = ?", c.GetUint("id"))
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
	if err = db.AutoMigrate(&User{}, &Court{}, &Booking{}); err != nil {
		log.Fatal(err)
	}

	r := gin.Default()
	r.POST("/register", register)
	r.POST("/login", login)
	a := r.Group("/", auth)
	a.GET("/courts", func(c *gin.Context) {
		list := []Court{}
		db.Find(&list)
		c.JSON(200, list)
	})
	a.POST("/courts", addCourt)
	a.GET("/courts/:id/booked", func(c *gin.Context) {
		hours := []int{}
		db.Model(&Booking{}).Where("court_id = ? AND date = ?", c.Param("id"), c.Query("date")).Pluck("hour", &hours)
		c.JSON(200, hours)
	})
	a.POST("/bookings", book)
	a.GET("/bookings", func(c *gin.Context) {
		list := []Booking{}
		scope(c).Preload("Court").Order("date, hour").Find(&list)
		c.JSON(200, list)
	})
	a.PUT("/bookings/:id/approve", func(c *gin.Context) {
		id, _ := strconv.Atoi(c.Param("id"))
		if c.GetString("role") != "owner" || scope(c).Model(&Booking{}).Where("id = ?", id).Update("status", "approved").Error != nil {
			fail(c, 403, "Not allowed")
			return
		}
		c.Status(204)
	})
	a.DELETE("/bookings/:id", func(c *gin.Context) {
		id, _ := strconv.Atoi(c.Param("id"))
		scope(c).Where("id = ?", id).Delete(&Booking{})
		c.Status(204)
	})
	log.Fatal(r.Run(":8080"))
}
