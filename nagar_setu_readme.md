# Nagar Setu — Integrated Civic Issue Management Ecosystem

**Nagar Setu** is an end-to-end civic governance and infrastructure management platform engineered to streamline communication and operational workflows between citizens, municipal administrators, and field personnel.

This monorepo contains the source code for all **three client applications** within the ecosystem, synchronized in real time via a unified Firebase backend:

1. **Nagar Setu (Citizen Client):** A mobile application enabling residents to report civic infrastructure issues, monitor resolution progress, and access official municipal advisories.

2. **Nagar Setu Admin (Command & Analytics Portal):** A multi-platform management interface (Web, Desktop, and Mobile) designed for municipal authorities to triage reports, analyze geospatial complaint density, allocate field resources, and publish public notices.

3. **Nagar Setu Staff (Field Operations Client):** A dedicated mobile tool for municipal field engineers and technicians to navigate to reported coordinates, log operational remarks, and submit photographic verification of completed work.

## System Architecture & Core Capabilities

### 1. Nagar Setu (Citizen Application)

* **Passwordless Authentication:** Secure mobile verification utilizing Phone Number and One-Time Password (OTP) authentication via Firebase Auth.

* **Geotagged Issue Reporting:** Structured reporting across primary infrastructure categories (*Road Infrastructure*, *Streetlighting*, *Drainage & Hydrology*, and *Sanitation*) featuring granular sub-categories, multi-image camera capture, automated GPS coordinate extraction, and reverse geocoding.

* **Real-Time Lifecycle Tracking:** Categorized ticket views (*Pending*, *In Progress*, *Resolved*) providing transparent status updates alongside comparative "Before & After" photographic evidence upon resolution.

* **Civic Transparency & Advisories:** Dedicated feeds showcasing recently completed municipal projects and department-specific public notices.

### 2. Nagar Setu Admin (Management & Geospatial Analytics)

* **Cross-Platform Command Center:** Adaptive layouts optimized for both wide-screen desktop control rooms and mobile field supervision.

* **Triage & Resource Allocation:** Multi-parameter filtering by ticket status and department, workload-based staff sorting, and atomic batch assignment operations.

* **Geospatial Visualization & Hotspot Mapping:** Interactive Google Maps integration plotting live issue markers and density heatmaps to identify high-priority urban maintenance zones.

* **Content & Showcase Governance:** Administrative controls to publish official municipal notices and curate resolved tickets for public display on the citizen portal.

### 3. Nagar Setu Staff (Field Operations Application)

* **Real-Time Work Queue:** Live synchronization of active (*In Progress*) assignments tailored to the authenticated technician's profile.

* **Turn-by-Turn Site Navigation:** Direct handoff of stored `GeoPoint` coordinates to external mapping applications for rapid dispatch.

* **Mandatory Proof-of-Work Verification:** Enforces live on-site camera capture and optional status remarks prior to transitioning a ticket to *Resolved*, ensuring strict operational accountability.

## Technology Stack

* **Application Framework:** Flutter & Dart (Targeting Android, iOS, Web, and Desktop)

* **Database & Synchronization:** Firebase Cloud Firestore (Real-time NoSQL listeners, sub-collections, and atomic `WriteBatch` transactions)

* **Identity & Access Management:** Firebase Authentication (Phone OTP for citizens; Email/Password role-based access for administrators and field staff)

* **Object Storage:** Firebase Cloud Storage (Compressed before-and-after photographic evidence)

* **Geospatial & Location Services:**

  * `google_maps_flutter` (Interactive map rendering and custom category markers)

  * `geolocator` & `geocoding` (High-accuracy GPS positioning and address resolution)

  * `url_launcher` (Deep-linking to external navigation providers)

* **Core Packages:** `image_picker`, `intl`, `google_fonts`

## Firestore Data Schema

Data consistency across all three applications is maintained through the following primary Firestore collections:

| Collection | Description & Key Attributes | 
| ----- | ----- | 
| **`users`** | Citizen profiles (`uid`, `name`, `phone`, `createdAt`). | 
| **`staff`** | Field personnel records (`name`, `email`, `phoneNo`, `department`, `designation`, `Works Assigned` array). | 
| **`complaints`** | Core ticket documents (`title`, `description`, `category`, `subCategory`, `status`, `geopoint`, `location`, `imageUrls`, `afterImageUrl`, `assignedTo`, `assignedToId`, `createdAt`), supplemented by a `remarks` sub-collection for audit logs. | 
| **`notices`** | Official municipal broadcasts (`title`, `content`, `category`, `date`). | 
| **`achivements`** | Curated references to resolved complaint IDs featured on the citizen home screen. | 

## Repository Structure

```
nagar-setu/
├── nagar_setu_citizen/       # Citizen mobile client
├── nagar_setu_admin/         # Administrative portal (Web/Desktop & Mobile)
├── nagar_setu_staff/         # Field personnel mobile client
└── README.md                 # System documentation

```

## Local Development & Setup

### Prerequisites

* **Flutter SDK:** `>=3.0.0`

* **Dart SDK:** Compatible with your installed Flutter version

* **Firebase Project:** Configured with Authentication, Cloud Firestore, and Cloud Storage enabled.

* **Google Cloud Platform:** Active project with **Maps SDK** (Android/iOS/Web) and **Geocoding API** enabled.

### Installation Steps

1. **Clone the Repository**

   ```
   git clone https://github.com/hitesh264/nagarsetu.git
   cd nagarsetu
   
   ```

2. **Configure Firebase Services**

   * Register the three applications within your Firebase Console pointing to the same backend project.

   * Execute the FlutterFire CLI inside each application directory (`nagar_setu_citizen`, `nagar_setu_admin`, `nagar_setu_staff`) to generate the required `firebase_options.dart` configuration files:

     ```
     flutterfire configure
     
     ```

3. **Configure Maps API Keys**

   * Insert your Google Maps API key into `android/app/src/main/AndroidManifest.xml` and `ios/Runner/AppDelegate.swift` for mobile builds, as well as `web/index.html` if deploying the Admin portal to the web.

4. **Install Dependencies & Run**
   Navigate to the desired application directory and launch the build:

   ```
   cd nagar_setu_citizen   # Alternatively: nagar_setu_admin or nagar_setu_staff
   flutter pub get
   flutter run
   
   ```

## Contributing

Contributions, issue reports, and pull requests are welcome. For major architectural changes, please open an issue first to discuss the proposed modifications.

## License

Distributed under the MIT License. See [`LICENSE`](LICENSE) for more information.