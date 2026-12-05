#[path = "../features.rs"]
mod features;

use features::{extract_features, QuantizedModel, CLASSES, TOTAL_DIM};
use std::fs;
use std::path::Path;

struct Sample {
    class_name: &'static str,
    text: &'static str,
    flat_ui: f32,
    edge_sharp: f32,
    palette_sp: f32,
}

fn training_corpus() -> Vec<Sample> {
    vec![
        // 1. ephemeral (OTPs & Codes)
        Sample { class_name: "ephemeral", text: "Your verification code is 482910. Valid for 10 minutes. Do not share OTP.", flat_ui: 0.72, edge_sharp: 0.35, palette_sp: 0.55 },
        Sample { class_name: "ephemeral", text: "619402 is your one-time password for login. Expires in 5 mins.", flat_ui: 0.75, edge_sharp: 0.32, palette_sp: 0.58 },
        Sample { class_name: "ephemeral", text: "2FA Security Code: 993104. Use this temporary code to sign in.", flat_ui: 0.70, edge_sharp: 0.30, palette_sp: 0.52 },
        Sample { class_name: "ephemeral", text: "Enter OTP 7741 to verify your mobile number. Do not share with anyone.", flat_ui: 0.74, edge_sharp: 0.34, palette_sp: 0.54 },
        Sample { class_name: "ephemeral", text: "Auth code 331982. Session expires in 3 minutes.", flat_ui: 0.71, edge_sharp: 0.31, palette_sp: 0.50 },

        // 2. qr (QR & Barcodes)
        Sample { class_name: "qr", text: "Scan QR code to check in. Passcode Barcode 94810234", flat_ui: 0.78, edge_sharp: 0.45, palette_sp: 0.72 },
        Sample { class_name: "qr", text: "QR Code Scanner. Point camera at barcode to redeem pass.", flat_ui: 0.80, edge_sharp: 0.48, palette_sp: 0.70 },
        Sample { class_name: "qr", text: "Digital entry barcode. Scan at kiosk gate 4.", flat_ui: 0.76, edge_sharp: 0.42, palette_sp: 0.68 },
        Sample { class_name: "qr", text: "Show this QR code at counter for instant verification.", flat_ui: 0.77, edge_sharp: 0.44, palette_sp: 0.71 },

        // 3. payment (UPI & Payment Receipts)
        Sample { class_name: "payment", text: "Google Pay Paid ₹450 to Rahul Sharma UPI ID rahul@okaxis UTR 412988310299 Transaction Successful", flat_ui: 0.78, edge_sharp: 0.32, palette_sp: 0.62 },
        Sample { class_name: "payment", text: "PhonePe Payment Successful ₹1,299.00 Paid to BigBasket UPI Ref No 329104857123", flat_ui: 0.79, edge_sharp: 0.34, palette_sp: 0.60 },
        Sample { class_name: "payment", text: "Paytm Money Sent ₹850 to Kirana Store@paytm Wallet UPI Transaction ID 9928172635", flat_ui: 0.76, edge_sharp: 0.31, palette_sp: 0.58 },
        Sample { class_name: "payment", text: "BHIM UPI Transfer Completed Rs. 2,500 debited via NEFT IMPS merchant@ybl", flat_ui: 0.75, edge_sharp: 0.30, palette_sp: 0.57 },
        Sample { class_name: "payment", text: "Payment Receipt Amount Paid $49.99 Card ending 4812 Auth code approved", flat_ui: 0.74, edge_sharp: 0.33, palette_sp: 0.59 },

        // 4. bills (Bills & Invoices)
        Sample { class_name: "bills", text: "Electricity Bill Invoice #EL-88219 Consumer No 10293847 Due Date 15 Oct Total Amount Due ₹1,840", flat_ui: 0.75, edge_sharp: 0.35, palette_sp: 0.60 },
        Sample { class_name: "bills", text: "Airtel Broadband Fiber Bill Statement GSTIN 29AABCA1234F1Z5 Monthly Plan ₹999 Pay Now", flat_ui: 0.74, edge_sharp: 0.33, palette_sp: 0.58 },
        Sample { class_name: "bills", text: "Jio Mobile Recharge Receipt Plan ₹299 Tax Invoice CGST SGST Total Paid", flat_ui: 0.76, edge_sharp: 0.34, palette_sp: 0.61 },
        Sample { class_name: "bills", text: "Water Utility Bill Municipal Corporation Billing Cycle Sep Due ₹420", flat_ui: 0.73, edge_sharp: 0.32, palette_sp: 0.57 },
        Sample { class_name: "bills", text: "Tax Invoice Subtotal ₹3,400 GST 18% Grand Total ₹4,012 Invoice Number INV-2026-991", flat_ui: 0.77, edge_sharp: 0.36, palette_sp: 0.63 },

        // 5. medical (Medical Prescriptions & Reports)
        Sample { class_name: "medical", text: "Dr. Mehta Clinic Rx Prescription Tab Paracetamol 500mg BD for 5 days Syrup Azithromycin Diagnosis Viral Fever", flat_ui: 0.73, edge_sharp: 0.29, palette_sp: 0.56 },
        Sample { class_name: "medical", text: "Diagnostic Lab Report Complete Blood Count Hemoglobin 13.8 g/dL WBC Platelet Reference Range", flat_ui: 0.76, edge_sharp: 0.34, palette_sp: 0.62 },
        Sample { class_name: "medical", text: "Apollo Pharmacy Medical Bill Patient Age 34 Dosage 1-0-1 after food Capsule Vitamin D3", flat_ui: 0.72, edge_sharp: 0.31, palette_sp: 0.55 },
        Sample { class_name: "medical", text: "Pathology Lab Result HbA1c 5.6% Fasting Glucose 92 mg/dL Normal", flat_ui: 0.75, edge_sharp: 0.33, palette_sp: 0.60 },

        // 6. reports (Bank Statements & Balances / Analytics Reports)
        Sample { class_name: "reports", text: "HDFC Bank Mini Statement Available Balance ₹48,920.50 Account XXXX8812 Last 5 Transactions Credit Debit", flat_ui: 0.78, edge_sharp: 0.35, palette_sp: 0.64 },
        Sample { class_name: "reports", text: "SBI Account Summary Closing Balance ₹1,12,450.00 Savings A/c Statement Oct 2026", flat_ui: 0.77, edge_sharp: 0.34, palette_sp: 0.63 },
        Sample { class_name: "reports", text: "ICICI NetBanking Account Balance ₹24,100.75 Ledger Balance Monthly Bank Statement", flat_ui: 0.79, edge_sharp: 0.36, palette_sp: 0.65 },
        Sample { class_name: "reports", text: "Quarterly Analytics Report Revenue Growth +18.4% Metrics KPI Summary PDF", flat_ui: 0.74, edge_sharp: 0.32, palette_sp: 0.59 },

        // 7. timetable (Timetables & Schedules)
        Sample { class_name: "timetable", text: "Class Timetable Monday 09:00 AM Data Structures 10:30 AM Operating Systems Lab Tuesday Algorithms", flat_ui: 0.75, edge_sharp: 0.38, palette_sp: 0.60 },
        Sample { class_name: "timetable", text: "Semester Exam Schedule Date Sheet 12 Nov 10:00 AM Mathematics Room 204 Shift Timing", flat_ui: 0.76, edge_sharp: 0.39, palette_sp: 0.61 },
        Sample { class_name: "timetable", text: "Work Shift Roster Weekly Schedule Mon-Fri 08:00 AM to 04:00 PM Team B", flat_ui: 0.74, edge_sharp: 0.35, palette_sp: 0.58 },
        Sample { class_name: "timetable", text: "University Lecture Routine Period 1 Physics Period 2 Chemistry Break 11:15 AM", flat_ui: 0.75, edge_sharp: 0.37, palette_sp: 0.59 },

        // 8. ticket (Tickets, Boarding Passes & Online Shopping Orders)
        Sample { class_name: "ticket", text: "Boarding Pass Flight AI-502 Gate 14 Seat 12A PNR: ABC123 Departure 06:45 AM Terminal 3", flat_ui: 0.77, edge_sharp: 0.36, palette_sp: 0.61 },
        Sample { class_name: "ticket", text: "IRCTC Train Ticket Confirmed PNR 4521983710 Coach B2 Berth 34 Lower Departure", flat_ui: 0.76, edge_sharp: 0.34, palette_sp: 0.60 },
        Sample { class_name: "ticket", text: "BookMyShow Movie Ticket Screen 2 Seat J14 J15 QR Entry Showtime 7:30 PM", flat_ui: 0.74, edge_sharp: 0.35, palette_sp: 0.56 },
        Sample { class_name: "ticket", text: "Amazon Order Confirmed Tracking ID: AWB998877 Arriving Tomorrow Return ID", flat_ui: 0.75, edge_sharp: 0.33, palette_sp: 0.58 },
        Sample { class_name: "ticket", text: "Flipkart Order Placed Shipped Out for Delivery Order ID OD4281920391", flat_ui: 0.75, edge_sharp: 0.33, palette_sp: 0.58 },

        // 9. forms (Documents & Forms)
        Sample { class_name: "forms", text: "Application Form Submitted Reference Number APP-2026-99182 Status Under Review", flat_ui: 0.76, edge_sharp: 0.34, palette_sp: 0.61 },
        Sample { class_name: "forms", text: "Passport Renewal Form Acknowledgement Receipt ARN 26-1002938471", flat_ui: 0.77, edge_sharp: 0.35, palette_sp: 0.62 },
        Sample { class_name: "forms", text: "Google Forms Response Recorded Registration Survey Submitted", flat_ui: 0.78, edge_sharp: 0.33, palette_sp: 0.63 },
        Sample { class_name: "forms", text: "Admission Application Status Verified Document Snippet Reference ID", flat_ui: 0.74, edge_sharp: 0.31, palette_sp: 0.59 },

        // 10. maps (Maps & Directions)
        Sample { class_name: "maps", text: "Google Maps Directions 24 min 8.4 km Fastest route via Outer Ring Rd Turn right", flat_ui: 0.62, edge_sharp: 0.38, palette_sp: 0.45 },
        Sample { class_name: "maps", text: "Dropped Pin Location Coordinates 12.9716 N 77.5946 E Share Directions Nearby", flat_ui: 0.60, edge_sharp: 0.36, palette_sp: 0.44 },
        Sample { class_name: "maps", text: "Route Preview ETA 18 mins Traffic light Turn left onto MG Road", flat_ui: 0.64, edge_sharp: 0.39, palette_sp: 0.46 },
        Sample { class_name: "maps", text: "Uber Pickup Location Landmark Metro Station Gate 2 Navigation", flat_ui: 0.65, edge_sharp: 0.37, palette_sp: 0.48 },

        // 11. notes (Handwritten & Typed Notes)
        Sample { class_name: "notes", text: "Study Notes Chapter 4 Thermodynamics Key Points Entropy increases in isolated systems", flat_ui: 0.74, edge_sharp: 0.28, palette_sp: 0.58 },
        Sample { class_name: "notes", text: "Apple Notes Quick Reminder Meeting notes architecture brainstorm bullet points", flat_ui: 0.78, edge_sharp: 0.30, palette_sp: 0.64 },
        Sample { class_name: "notes", text: "import \"package:flutter/material.dart\" class MyApp extends StatelessWidget Widget build", flat_ui: 0.76, edge_sharp: 0.36, palette_sp: 0.60 },
        Sample { class_name: "notes", text: "Handwritten Lecture Summary Biology Mitosis Prophase Metaphase Anaphase", flat_ui: 0.66, edge_sharp: 0.25, palette_sp: 0.50 },

        // 12. social (Chat Conversations & Social Media Posts)
        Sample { class_name: "social", text: "WhatsApp Chat Today 9:41 PM Hey are we still meeting at 6? Yes see you soon! Double tick", flat_ui: 0.71, edge_sharp: 0.30, palette_sp: 0.52 },
        Sample { class_name: "social", text: "Telegram Group Channel Message Forwarded reply unread messages", flat_ui: 0.72, edge_sharp: 0.31, palette_sp: 0.53 },
        Sample { class_name: "social", text: "Instagram Post Liked by 1,240 others View all 48 comments Caption #travel", flat_ui: 0.52, edge_sharp: 0.28, palette_sp: 0.38 },
        Sample { class_name: "social", text: "X Twitter Thread Reposts 412 Likes 2.8K Reply @dev_handle", flat_ui: 0.74, edge_sharp: 0.32, palette_sp: 0.55 },
        Sample { class_name: "social", text: "LinkedIn Update Congratulations on the new role! 84 reactions 12 comments", flat_ui: 0.73, edge_sharp: 0.31, palette_sp: 0.54 },

        // 13. greetings (Greetings & Wishes)
        Sample { class_name: "greetings", text: "Happy Birthday! Wishing you joy, health and success on your special day", flat_ui: 0.45, edge_sharp: 0.22, palette_sp: 0.35 },
        Sample { class_name: "greetings", text: "Good Morning Have a blessed and wonderful day ahead!", flat_ui: 0.42, edge_sharp: 0.20, palette_sp: 0.32 },
        Sample { class_name: "greetings", text: "Happy Diwali Festival of Lights Warm wishes to you and your family", flat_ui: 0.44, edge_sharp: 0.24, palette_sp: 0.34 },

        // 14. posters (Posters & Flyers)
        Sample { class_name: "posters", text: "Grand Opening Sale 50% OFF Live Music Food Stalls Register Now Flyer", flat_ui: 0.48, edge_sharp: 0.28, palette_sp: 0.38 },
        Sample { class_name: "posters", text: "Workshop Poster Tech Summit 2026 Free Entry Limited Seats Scan to Register", flat_ui: 0.52, edge_sharp: 0.30, palette_sp: 0.42 },

        // 15. wishlist (Product Wishlists)
        Sample { class_name: "wishlist", text: "Saved for Later Add to Cart Sony WH-1000XM5 Headphones ₹24,990 In Stock Wishlist", flat_ui: 0.68, edge_sharp: 0.32, palette_sp: 0.52 },
        Sample { class_name: "wishlist", text: "My Wishlist Mechanical Keyboard Keychron K2 Price Drop Alert Buy Now", flat_ui: 0.69, edge_sharp: 0.33, palette_sp: 0.53 },
        Sample { class_name: "wishlist", text: "Home Decor Standing Desk Lamp Ikea Saved Items Compare Price", flat_ui: 0.67, edge_sharp: 0.31, palette_sp: 0.50 },

        // 16. career (Jobs & Career)
        Sample { class_name: "career", text: "Software Engineer Job Opening Remote Full Time Apply Now Resume CV", flat_ui: 0.75, edge_sharp: 0.33, palette_sp: 0.59 },
        Sample { class_name: "career", text: "Interview Invitation Zoom Link Tomorrow 11:00 AM HR Recruiter Offer Letter", flat_ui: 0.76, edge_sharp: 0.32, palette_sp: 0.60 },

        // 17. coupons (Coupons & Promo Codes)
        Sample { class_name: "coupons", text: "Promo Code SAVE20 Flat 20% OFF on orders above ₹499 Copy Code Expires Soon", flat_ui: 0.70, edge_sharp: 0.34, palette_sp: 0.54 },
        Sample { class_name: "coupons", text: "Gift Card Voucher Code X9K2-M8P1-Q4R7 Cashback Reward Scratch Card", flat_ui: 0.68, edge_sharp: 0.33, palette_sp: 0.52 },
        Sample { class_name: "coupons", text: "Apply Coupon WELCOME50 Extra ₹150 Cashback Discount Voucher", flat_ui: 0.71, edge_sharp: 0.35, palette_sp: 0.55 },

        // 18. general (General & Updates)
        Sample { class_name: "general", text: "App Update Available Version 2.4.1 Bug fixes and performance improvements", flat_ui: 0.74, edge_sharp: 0.31, palette_sp: 0.56 },
        Sample { class_name: "general", text: "System Notification Backup completed successfully 2 hours ago", flat_ui: 0.75, edge_sharp: 0.30, palette_sp: 0.57 },

        // 19. protected (IDs & Official Cards)
        Sample { class_name: "protected", text: "Government of India Aadhaar Card Masked XXXX XXXX 4821 DOB Year of Birth", flat_ui: 0.66, edge_sharp: 0.32, palette_sp: 0.50 },
        Sample { class_name: "protected", text: "Income Tax Department PAN Card Permanent Account Number ABCDE1234F", flat_ui: 0.65, edge_sharp: 0.31, palette_sp: 0.49 },
        Sample { class_name: "protected", text: "Driving Licence DL No KA01 20200012345 Valid Till 2040 Vehicle RC", flat_ui: 0.64, edge_sharp: 0.30, palette_sp: 0.48 },
        Sample { class_name: "protected", text: "Passport Republic of India Passport No Z4829102 Expiry Date", flat_ui: 0.67, edge_sharp: 0.32, palette_sp: 0.51 },

        // 20. slides (Presentations & Slides)
        Sample { class_name: "slides", text: "Slide 14 of 32 System Architecture Microservices Overview Q&A Webinar Deck", flat_ui: 0.72, edge_sharp: 0.34, palette_sp: 0.56 },
        Sample { class_name: "slides", text: "PowerPoint Presentation Key Takeaways Online Class Lecture Slide 7", flat_ui: 0.74, edge_sharp: 0.35, palette_sp: 0.58 },
        Sample { class_name: "slides", text: "Zoom Screen Share Meeting Slide Deck Agenda Market Strategy", flat_ui: 0.70, edge_sharp: 0.33, palette_sp: 0.54 },

        // 21. code_errors (Code & Technical Errors)
        Sample { class_name: "code_errors", text: "Traceback (most recent call last): File main.py line 42 NullPointerException Error: connection refused", flat_ui: 0.80, edge_sharp: 0.42, palette_sp: 0.68 },
        Sample { class_name: "code_errors", text: "npm ERR! code ERESOLVE unable to resolve dependency tree exit code 1 stderr", flat_ui: 0.82, edge_sharp: 0.44, palette_sp: 0.70 },
        Sample { class_name: "code_errors", text: "Fatal Exception: Stack trace at com.app.MainActivity.onCreate RuntimeError 500 Internal Server Error", flat_ui: 0.79, edge_sharp: 0.41, palette_sp: 0.66 },
        Sample { class_name: "code_errors", text: "rustc error[E0382]: borrow of moved value terminal bash segfault core dumped", flat_ui: 0.81, edge_sharp: 0.43, palette_sp: 0.69 },

        // 22. todo (To-Do Lists & Checklists)
        Sample { class_name: "todo", text: "To-Do List [ ] Buy milk and eggs [x] Pay internet bill [ ] Pack charger Grocery List", flat_ui: 0.78, edge_sharp: 0.32, palette_sp: 0.64 },
        Sample { class_name: "todo", text: "Packing Checklist ☐ Passport ☐ Boarding Pass ☑ Sunglasses Daily Tasks", flat_ui: 0.77, edge_sharp: 0.31, palette_sp: 0.63 },
        Sample { class_name: "todo", text: "Shopping Checklist Tomatoes Onions Bread Coffee Reminder Tasks Today", flat_ui: 0.76, edge_sharp: 0.30, palette_sp: 0.61 },

        // 23. contacts (Contact Details)
        Sample { class_name: "contacts", text: "Contact Card Dr. Arjun Nair Mobile +91 98450 12345 Email arjun.nair@clinic.org", flat_ui: 0.75, edge_sharp: 0.32, palette_sp: 0.59 },
        Sample { class_name: "contacts", text: "Visiting Card Business Contact Phone +1 415 555 0198 Website Address", flat_ui: 0.72, edge_sharp: 0.31, palette_sp: 0.56 },
        Sample { class_name: "contacts", text: "Add to Contacts Call Message WhatsApp Video Phone Number +91 99001 12233", flat_ui: 0.77, edge_sharp: 0.33, palette_sp: 0.61 },

        // 24. memes (Memes & Jokes)
        Sample { class_name: "memes", text: "POV: When the code compiles on the first try Nobody: Me at 3am LOL meme", flat_ui: 0.40, edge_sharp: 0.24, palette_sp: 0.30 },
        Sample { class_name: "memes", text: "Bro really thought it would work haha funniest joke lmao bruh", flat_ui: 0.42, edge_sharp: 0.25, palette_sp: 0.32 },
        Sample { class_name: "memes", text: "Expectation vs Reality Me trying to sleep Brain: remember that typo", flat_ui: 0.39, edge_sharp: 0.23, palette_sp: 0.29 },

        // 25. quotes (Quotes & Motivation)
        Sample { class_name: "quotes", text: "The only way to do great work is to love what you do. — Steve Jobs Quote of the Day", flat_ui: 0.65, edge_sharp: 0.26, palette_sp: 0.52 },
        Sample { class_name: "quotes", text: "Book Excerpt Atomic Habits Small habits make a big difference James Clear", flat_ui: 0.72, edge_sharp: 0.28, palette_sp: 0.58 },
        Sample { class_name: "quotes", text: "Daily Motivation Discipline equals freedom Keep going never give up", flat_ui: 0.60, edge_sharp: 0.24, palette_sp: 0.48 },

        // 26. hotels (Hotel & Stay Bookings)
        Sample { class_name: "hotels", text: "Airbnb Booking Confirmed Check-in 18 Nov 2:00 PM Check-out 21 Nov Reservation Code HM9281", flat_ui: 0.74, edge_sharp: 0.33, palette_sp: 0.57 },
        Sample { class_name: "hotels", text: "MakeMyTrip Hotel Voucher Taj Residency Deluxe Room Check-in Details Booking ID", flat_ui: 0.75, edge_sharp: 0.34, palette_sp: 0.58 },
        Sample { class_name: "hotels", text: "Booking.com Property Address 2 Guests 3 Nights Free Cancellation", flat_ui: 0.73, edge_sharp: 0.32, palette_sp: 0.56 },

        // 27. food_orders (Food Orders & Menus)
        Sample { class_name: "food_orders", text: "Swiggy Order Tracking Your food is being prepared Arriving in 22 mins Paneer Butter Masala", flat_ui: 0.71, edge_sharp: 0.32, palette_sp: 0.53 },
        Sample { class_name: "food_orders", text: "Zomato Delivery Partner is on the way Restaurant Menu Biryani ₹320", flat_ui: 0.70, edge_sharp: 0.31, palette_sp: 0.52 },
        Sample { class_name: "food_orders", text: "Domino's Pizza Order Confirmed Baking in oven Extra Cheese Garlic Bread", flat_ui: 0.69, edge_sharp: 0.30, palette_sp: 0.50 },

        // 28. recipes (Recipes & Cooking Tips)
        Sample { class_name: "recipes", text: "Recipe Ingredients 2 cups flour 1 tsp baking powder Prep Time 15 mins Cook Time 25 mins Bake at 180C", flat_ui: 0.68, edge_sharp: 0.28, palette_sp: 0.50 },
        Sample { class_name: "recipes", text: "Step-by-step Masala Chai Recipe Boil water add ginger cardamom tea leaves simmer", flat_ui: 0.66, edge_sharp: 0.27, palette_sp: 0.48 },
        Sample { class_name: "recipes", text: "Cooking Tips How to make crispy dosa Batter fermentation salt pan", flat_ui: 0.67, edge_sharp: 0.28, palette_sp: 0.49 },

        // 29. movies (Movie & Show Recommendations)
        Sample { class_name: "movies", text: "IMDb 8.7/10 Watchlist Netflix Season 2 Episode 4 Sci-Fi Thriller Trailer", flat_ui: 0.55, edge_sharp: 0.28, palette_sp: 0.40 },
        Sample { class_name: "movies", text: "Prime Video Top 10 Shows to Watch Rotten Tomatoes 94% Add to Watchlist", flat_ui: 0.56, edge_sharp: 0.29, palette_sp: 0.41 },
        Sample { class_name: "movies", text: "Disney+ Hotstar Movie Recommendation Release Date Cast Director", flat_ui: 0.54, edge_sharp: 0.27, palette_sp: 0.39 },

        // 30. music (Music & Playlists)
        Sample { class_name: "music", text: "Spotify Now Playing Blinding Lights The Weeknd Add to Playlist Liked Songs 3:20", flat_ui: 0.62, edge_sharp: 0.28, palette_sp: 0.46 },
        Sample { class_name: "music", text: "YouTube Music Lo-Fi Beats Chill Mix Queue Shuffle Repeat Track", flat_ui: 0.60, edge_sharp: 0.27, palette_sp: 0.45 },
        Sample { class_name: "music", text: "Apple Music Top Songs 2026 Album Lyrics Listen Now", flat_ui: 0.63, edge_sharp: 0.29, palette_sp: 0.47 },

        // 31. fashion (Fashion & Outfits)
        Sample { class_name: "fashion", text: "Outfit Inspiration Oversized Linen Shirt Beige Trousers Size Chart M L XL Styling", flat_ui: 0.52, edge_sharp: 0.26, palette_sp: 0.38 },
        Sample { class_name: "fashion", text: "Myntra Zara Casual Streetwear Color Combination Sneakers Denim Jacket", flat_ui: 0.54, edge_sharp: 0.27, palette_sp: 0.40 },
        Sample { class_name: "fashion", text: "Women's Kurta Ethnic Wear Size Guide Chest Waist Fit", flat_ui: 0.53, edge_sharp: 0.26, palette_sp: 0.39 },

        // 32. fitness (Fitness & Workouts)
        Sample { class_name: "fitness", text: "Workout Routine Push Day Bench Press 4 sets x 10 reps Squats Deadlift Calories 420 kcal", flat_ui: 0.68, edge_sharp: 0.31, palette_sp: 0.50 },
        Sample { class_name: "fitness", text: "Daily Step Count Milestone 10,450 Steps 7.8 km Heart Rate 118 bpm Strava", flat_ui: 0.72, edge_sharp: 0.33, palette_sp: 0.55 },
        Sample { class_name: "fitness", text: "High Protein Diet Plan Breakfast Oats Whey Protein Macro Split", flat_ui: 0.70, edge_sharp: 0.30, palette_sp: 0.52 },

        // 33. gaming (Gaming & Scores)
        Sample { class_name: "gaming", text: "Victory Royale! Match Stats 12 Kills K/D 4.2 High Score 28,450 XP Rank Diamond", flat_ui: 0.50, edge_sharp: 0.32, palette_sp: 0.36 },
        Sample { class_name: "gaming", text: "Valorant Leaderboard MVP Combat Score 312 Character Build Loadout", flat_ui: 0.52, edge_sharp: 0.33, palette_sp: 0.38 },
        Sample { class_name: "gaming", text: "BGMI Chicken Dinner Tier Rating Points Leaderboard", flat_ui: 0.49, edge_sharp: 0.31, palette_sp: 0.35 },

        // 34. wifi_network (Wi-Fi Passwords & Network Info)
        Sample { class_name: "wifi_network", text: "Wi-Fi Network SSID HomeFiber_5G Password: SunnyDay#2026 Security WPA2 IP 192.168.1.1", flat_ui: 0.79, edge_sharp: 0.36, palette_sp: 0.65 },
        Sample { class_name: "wifi_network", text: "Router QR Code Scan to Connect Wi-Fi Guest Network Subnet Mask Gateway DNS", flat_ui: 0.78, edge_sharp: 0.38, palette_sp: 0.66 },
        Sample { class_name: "wifi_network", text: "Hotspot Settings Network Name AndroidAP WPA3 Personal", flat_ui: 0.80, edge_sharp: 0.35, palette_sp: 0.67 },

        // 35. app_settings (App Settings & Tutorials)
        Sample { class_name: "app_settings", text: "Settings Developer Options USB Debugging Enable Toggle Tutorial Step 1 Open Privacy", flat_ui: 0.82, edge_sharp: 0.34, palette_sp: 0.68 },
        Sample { class_name: "app_settings", text: "How to Enable Dark Mode Step 2 Tap Display Preferences Software Configuration", flat_ui: 0.80, edge_sharp: 0.33, palette_sp: 0.66 },
        Sample { class_name: "app_settings", text: "Permissions Location Camera Microphone App Info Clear Cache", flat_ui: 0.81, edge_sharp: 0.34, palette_sp: 0.67 },

        // 36. wallpapers (Wallpapers & Lock Screens)
        Sample { class_name: "wallpapers", text: "Lock Screen Preview 10:42 Tuesday October 15 Swipe up to unlock Set as Wallpaper", flat_ui: 0.35, edge_sharp: 0.18, palette_sp: 0.25 },
        Sample { class_name: "wallpapers", text: "Aesthetic Minimalist Wallpaper 4K AMOLED Home Screen Preview", flat_ui: 0.32, edge_sharp: 0.16, palette_sp: 0.22 },

        // 37. calendar_events (Calendar Events & Invites)
        Sample { class_name: "calendar_events", text: "You're Invited! Wedding Ceremony Save the Date Nov 24 6:00 PM Venue Taj Palace RSVP", flat_ui: 0.62, edge_sharp: 0.28, palette_sp: 0.48 },
        Sample { class_name: "calendar_events", text: "Google Calendar Event Reminder Product Launch Webinar Thu 3:00 PM Join Meet", flat_ui: 0.72, edge_sharp: 0.34, palette_sp: 0.56 },
        Sample { class_name: "calendar_events", text: "Google Calendar Event Reminder Weekly Team Sync Thu 3:00 PM Join Meet", flat_ui: 0.74, edge_sharp: 0.33, palette_sp: 0.58 },
        Sample { class_name: "calendar_events", text: "Birthday Party Invite Event Flyer Date Time Location RSVP", flat_ui: 0.60, edge_sharp: 0.27, palette_sp: 0.46 },

        // 38. news (News & Headlines)
        Sample { class_name: "news", text: "Breaking News Reserve Bank Announces Repo Rate Decision Read Full Article 10 mins ago", flat_ui: 0.68, edge_sharp: 0.30, palette_sp: 0.50 },
        Sample { class_name: "news", text: "Weather Alert Heavy Rain Warning Issued for Coastal Districts Today Forecast", flat_ui: 0.66, edge_sharp: 0.29, palette_sp: 0.48 },
        Sample { class_name: "news", text: "Live Sports Score India vs Australia 284/4 Overs 42.3 Match Headline", flat_ui: 0.67, edge_sharp: 0.31, palette_sp: 0.49 },

        // 39. blank_captures (Accidental / Blank Captures)
        Sample { class_name: "blank_captures", text: "", flat_ui: 0.96, edge_sharp: 0.04, palette_sp: 0.94 },
        Sample { class_name: "blank_captures", text: "10:42", flat_ui: 0.92, edge_sharp: 0.08, palette_sp: 0.90 },
        Sample { class_name: "blank_captures", text: "5G 84%", flat_ui: 0.93, edge_sharp: 0.07, palette_sp: 0.91 },
        Sample { class_name: "blank_captures", text: "...", flat_ui: 0.95, edge_sharp: 0.05, palette_sp: 0.93 },
    ]
}

fn main() {
    let corpus = training_corpus();
    let num_classes = CLASSES.len();
    let dim = TOTAL_DIM;

    let class_index = |name: &str| -> usize {
        CLASSES.iter().position(|&c| c == name).expect("unknown class")
    };

    // Build augmented training set (original + dropped-punctuation / jittered UI features)
    let mut x_data: Vec<[f32; TOTAL_DIM]> = Vec::new();
    let mut y_data: Vec<usize> = Vec::new();

    for (idx, s) in corpus.iter().enumerate() {
        let label = class_index(s.class_name);
        x_data.push(extract_features(s.text, s.flat_ui, s.edge_sharp, s.palette_sp));
        y_data.push(label);

        // Augment 1: slightly perturbed visual features
        let j = ((idx % 5) as f32 - 2.0) * 0.02;
        x_data.push(extract_features(
            s.text,
            (s.flat_ui + j).clamp(0.0, 1.0),
            (s.edge_sharp - j).clamp(0.0, 1.0),
            (s.palette_sp + j).clamp(0.0, 1.0),
        ));
        y_data.push(label);

        // Augment 2: OCR whitespace/case variation for non-empty samples
        if !s.text.is_empty() {
            let noisy = s.text.replace(':', " ").replace('#', " ");
            x_data.push(extract_features(&noisy, s.flat_ui, s.edge_sharp, s.palette_sp));
            y_data.push(label);
        }
    }

    let mut weights = vec![0.0f32; num_classes * dim];
    let mut biases = vec![0.0f32; num_classes];
    let mut m_w = vec![0.0f32; num_classes * dim];
    let mut v_w = vec![0.0f32; num_classes * dim];
    let mut m_b = vec![0.0f32; num_classes];
    let mut v_b = vec![0.0f32; num_classes];

    let epochs = 260;
    let base_lr = 0.06f32;
    let l2 = 2e-5f32;
    let beta1 = 0.9f32;
    let beta2 = 0.999f32;
    let eps = 1e-8f32;
    let n = x_data.len() as f32;

    for epoch in 1..=epochs {
        let lr = base_lr
            * (0.5 * (1.0 + (std::f32::consts::PI * epoch as f32 / epochs as f32).cos())).max(0.08);
        let mut grad_w = vec![0.0f32; num_classes * dim];
        let mut grad_b = vec![0.0f32; num_classes];

        for (feat, &target) in x_data.iter().zip(y_data.iter()) {
            let mut logits = vec![0.0f32; num_classes];
            let mut max_l = f32::NEG_INFINITY;
            for c in 0..num_classes {
                let row = &weights[c * dim..(c + 1) * dim];
                let mut dot = biases[c];
                for i in 0..dim {
                    if feat[i] != 0.0 {
                        dot += row[i] * feat[i];
                    }
                }
                logits[c] = dot;
                if dot > max_l {
                    max_l = dot;
                }
            }
            let mut sum_exp = 0.0f32;
            for l in logits.iter_mut() {
                *l = (*l - max_l).exp();
                sum_exp += *l;
            }
            for c in 0..num_classes {
                let prob = logits[c] / sum_exp;
                let err = prob - if c == target { 1.0 } else { 0.0 };
                grad_b[c] += err;
                let gw_row = &mut grad_w[c * dim..(c + 1) * dim];
                for i in 0..dim {
                    if feat[i] != 0.0 {
                        gw_row[i] += err * feat[i];
                    }
                }
            }
        }

        let b1_corr = 1.0 - beta1.powi(epoch);
        let b2_corr = 1.0 - beta2.powi(epoch);
        for c in 0..num_classes {
            let gb = grad_b[c] / n;
            m_b[c] = beta1 * m_b[c] + (1.0 - beta1) * gb;
            v_b[c] = beta2 * v_b[c] + (1.0 - beta2) * gb * gb;
            biases[c] -= lr * (m_b[c] / b1_corr) / ((v_b[c] / b2_corr).sqrt() + eps);

            let w_row = &mut weights[c * dim..(c + 1) * dim];
            let gw_row = &grad_w[c * dim..(c + 1) * dim];
            let mw_row = &mut m_w[c * dim..(c + 1) * dim];
            let vw_row = &mut v_w[c * dim..(c + 1) * dim];
            for i in 0..dim {
                let g = (gw_row[i] / n) + l2 * w_row[i];
                mw_row[i] = beta1 * mw_row[i] + (1.0 - beta1) * g;
                vw_row[i] = beta2 * vw_row[i] + (1.0 - beta2) * g * g;
                w_row[i] -= lr * (mw_row[i] / b1_corr) / ((vw_row[i] / b2_corr).sqrt() + eps);
            }
        }
    }

    // Per-class int8 quantization
    let mut scales = vec![0.0f32; num_classes];
    let mut weights_q = vec![0i8; num_classes * dim];
    for c in 0..num_classes {
        let row = &weights[c * dim..(c + 1) * dim];
        let max_abs = row.iter().map(|v| v.abs()).fold(0.0f32, f32::max);
        let scale = if max_abs > 1e-8 { max_abs / 127.0 } else { 1e-8 };
        scales[c] = scale;
        for i in 0..dim {
            let q = (row[i] / scale).round().clamp(-127.0, 127.0) as i8;
            weights_q[c * dim + i] = q;
        }
    }

    let model = QuantizedModel {
        num_classes,
        dim,
        biases,
        scales,
        weights_q,
    };

    // Evaluate quantized model on original corpus
    let mut correct = 0usize;
    for s in &corpus {
        let feat = extract_features(s.text, s.flat_ui, s.edge_sharp, s.palette_sp);
        let ((pred, conf), _) = model.predict(&feat);
        if CLASSES[pred] == s.class_name {
            correct += 1;
        } else {
            eprintln!(
                "MISS: expected={} got={} ({:.2}) text={}",
                s.class_name, CLASSES[pred], conf, s.text
            );
        }
    }
    println!(
        "Quantized 39-class accuracy: {}/{} ({:.1}%)",
        correct,
        corpus.len(),
        100.0 * correct as f32 / corpus.len() as f32
    );

    let bin = model.to_bytes();
    let out_path = Path::new("assets/models/rust_35class_model.bin");
    if let Some(parent) = out_path.parent() {
        fs::create_dir_all(parent).expect("create assets/models");
    }
    fs::write(out_path, &bin).expect("write model bin");
    println!("Wrote {} ({} bytes)", out_path.display(), bin.len());
}
