import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
// TODO: Add these packages to your pubspec.yaml file:
// image_picker: ^1.0.4
// geolocator: ^10.1.0
// geocoding: ^2.1.0
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

// ===================================================================
// --- Location Service (New Helper Class) ---
// ===================================================================

/// A data class to hold both Position and formatted address string.
class LocationData {
  final Position position;
  final String address;
  final String city;

  LocationData({required this.position, required this.address, required this.city});
}

/// A service class to handle all location-related operations.
class LocationService {
  /// Fetches the current device location, requests permission, and returns [LocationData].
  Future<LocationData> getCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permissions are denied.');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions are permanently denied, we cannot request permissions.');
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      List<Placemark> placemarks =
          await placemarkFromCoordinates(position.latitude, position.longitude);
      
      Placemark place = placemarks[0];
      String address = "${place.street}, ${place.locality}, ${place.postalCode}, ${place.country}";
      String city = place.locality ?? 'Unknown City';

      return LocationData(position: position, address: address, city: city);
    } catch (e) {
      // Re-throw the exception to be handled by the caller.
      throw Exception('Failed to get location: $e');
    }
  }
}


// --- Data Model for an Achievement Card ---
class Achievement {
  final String title;
  final String location;
  final String beforeImageUrl;
  final String afterImageUrl;

  Achievement({
    required this.title,
    required this.location,
    required this.beforeImageUrl,
    required this.afterImageUrl,
  });

  // Factory constructor to create an Achievement from a Firestore document
  factory Achievement.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map<String, dynamic>;
    // Handle the new `imageUrls` field gracefully for the home screen display
    String firstImage = 'https://placehold.co/400x300/cccccc/000000?text=Before';
    if (data['imageUrls'] != null && (data['imageUrls'] as List).isNotEmpty) {
      firstImage = data['imageUrls'][0];
    } else if (data['beforeImageUrl'] != null) {
      // For backward compatibility
      firstImage = data['beforeImageUrl'];
    }

    return Achievement(
      title: data['title'] ?? 'No Title',
      location: data['location'] ?? 'No Location',
      beforeImageUrl: firstImage,
      afterImageUrl: data['afterImageUrl'] ??
          'https://placehold.co/400x300/7bed9f/000000?text=After',
    );
  }
}

// --- The Beautiful and Functional Home Screen ---
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocationService _locationService = LocationService();

  String _userName = 'Citizen';
  String? _currentCity;
  List<Achievement> _achievements = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    await Future.wait([
      _fetchData(),
      _fetchUserCity(),
    ]);
  }

  // --- Fetches user's current city for the app bar ---
  Future<void> _fetchUserCity() async {
    try {
      final locationData = await _locationService.getCurrentLocation();
      if (mounted) {
        setState(() {
          _currentCity = locationData.city;
        });
      }
    } catch (e) {
      // Silently fail or show a default location
      if(mounted) {
        setState(() {
          _currentCity = "Roorkee";
        });
      }
    }
  }


  // --- Fetches user's name and recent work from Firestore ---
  Future<void> _fetchData() async {
  if (!mounted) return;
  setState(() => _isLoading = true);

  final user = _auth.currentUser;
  if (user == null) {
    if (mounted) setState(() => _isLoading = false);
    return;
  }

  try {
    // 1️⃣ Fetch user's name
    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    if (userDoc.exists && mounted) {
      setState(() {
        _userName = userDoc.data()?['name'] ?? 'Citizen';
      });
    }

    // 2️⃣ Fetch the document that contains achievement IDs
    final achDoc = await _firestore.collection('achievement').doc('cnRSZmW5NIGEPEV0TmBK').get();

    if (!achDoc.exists) {
      throw Exception('Achievement document not found.');
    }

    // 3️⃣ Extract the list of complaint IDs
    List<dynamic> ids = achDoc.data()?['achievement'] ?? [];

    if (ids.isEmpty) {
      if (mounted) {
        setState(() => _achievements = []);
      }
      return;
    }

    // 4️⃣ Fetch each complaint document using its ID
    List<Achievement> fetchedAchievements = [];

    for (String id in ids) {
      final complaintSnap = await _firestore.collection('complaints').doc(id).get();
      if (complaintSnap.exists) {
        final data = complaintSnap.data()!;
        fetchedAchievements.add(
          Achievement(
            title: data['title'] ?? 'No Title',
            location: data['location'] ?? 'No Location',
            beforeImageUrl: (data['imageUrls'] != null && (data['imageUrls'] as List).isNotEmpty)
                ? data['imageUrls'][0]
                : 'https://placehold.co/400x300/cccccc/000000?text=Before',
            afterImageUrl: data['afterImageUrl'] ?? 'https://placehold.co/400x300/7bed9f/000000?text=After',
          ),
        );
      }
    }

    // 5️⃣ Update state
    if (mounted) {
      setState(() {
        _achievements = fetchedAchievements;
      });
    }

  } catch (e) {
    if (mounted) {
      _showErrorSnackBar('Failed to load data: $e');
    }
  } finally {
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
}


  // --- Navigates to the new Report Issue Screen ---
  void _navigateToReportForm(String category) async {
    // Awaiting the result to refresh data after a successful submission
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportIssueScreen(
          category: category,
          userName: _userName,
        ),
      ),
    );

    if (result == true) {
      _fetchData(); // Refresh the home screen data
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Nagar Setu',
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(
                  fontWeight: FontWeight.bold, color: const Color(0xFF333333)),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: CircleAvatar(
              backgroundColor: Colors.white,
              child: IconButton(
                icon: const Icon(Icons.notifications_none_outlined),
                color: Colors.grey[600],
                onPressed: () {},
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(30.0),
          child: Container(
            
             padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4),
            child: Row(
              children: [
                Icon(Icons.location_on, color: Theme.of(context).colorScheme.primary, size: 16),
                const SizedBox(width: 8),
                Text(
                  _currentCity ?? 'Loading location...',
                  style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.w500),
                )
              ],
            ),
          )
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _fetchData,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          children: <Widget>[
            const SizedBox(height: 16),
            Text(
              'Hello, $_userName!',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Let\'s make our city better, together.',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: Colors.grey[600]),
            ),
            const SizedBox(height: 32),
            Text(
              'Report an Issue',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: <Widget>[
                _CategoryCard(
                  icon: Icons.add_road_outlined,
                  label: 'Road Issue',
                  color: Colors.orange,
                  onTap: () => _navigateToReportForm('Road Issue'),
                ),
                _CategoryCard(
                  icon: Icons.lightbulb_outline,
                  label: 'Streetlight Issue',
                  color: Colors.amber,
                  onTap: () => _navigateToReportForm('Streetlight'),
                ),
                _CategoryCard(
                  icon: Icons.water_drop_outlined,
                  label: 'Flood/Drainage',
                  color: Colors.blue,
                  onTap: () => _navigateToReportForm('Drainage'),
                ),
                _CategoryCard(
                  icon: Icons.delete_outline,
                  label: 'Garbage Collection',
                  color: Colors.green,
                  onTap: () => _navigateToReportForm('Garbage'),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              'Recent Work',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _achievements.isEmpty
                    ? const Center(child: Text('No recent work to display yet.'))
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _achievements.length,
                        itemBuilder: (context, index) {
                          final achievement = _achievements[index];
                          return _AchievementCard(
                            title: achievement.title,
                            location: achievement.location,
                            beforeImageUrl: achievement.beforeImageUrl,
                            afterImageUrl: achievement.afterImageUrl,
                            onTap: () {},
                          );
                        },
                      ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

// --- Reusable Category Card Widget ---
class _CategoryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _CategoryCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color lightColor = HSLColor.fromColor(color)
        .withLightness((HSLColor.fromColor(color).lightness + 0.1).clamp(0.0, 1.0))
        .toColor();

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [lightColor, color],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(icon, size: 48.0, color: Colors.white.withOpacity(0.9)),
                const Spacer(),
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        height: 1.2,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- Reusable Achievement Card Widget ---
class _AchievementCard extends StatelessWidget {
  final String title;
  final String location;
  final String beforeImageUrl;
  final String afterImageUrl;
  final VoidCallback onTap;

  const _AchievementCard({
    required this.title,
    required this.location,
    required this.beforeImageUrl,
    required this.afterImageUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      shadowColor: Colors.black.withOpacity(0.05),
      margin: const EdgeInsets.only(bottom: 16.0),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Image.network(beforeImageUrl, height: 120, fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          Container(height: 120, color: Colors.grey[200])),
                ),
                const Icon(Icons.arrow_forward, color: Colors.grey),
                Expanded(
                  child: Image.network(afterImageUrl, height: 120, fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          Container(height: 120, color: Colors.grey[200])),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(location, style: TextStyle(color: Colors.grey[600])),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('Resolved',
                            style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                                fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===================================================================
// --- New Report Issue Screen (Redesigned) ---
// ===================================================================

class ReportIssueScreen extends StatefulWidget {
  final String category;
  final String userName;

  const ReportIssueScreen(
      {super.key, required this.category, required this.userName});

  @override
  State<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends State<ReportIssueScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final LocationService _locationService = LocationService();

  final List<XFile> _imageFiles = [];
  LocationData? _locationData;
  bool _isLocating = true;
  bool _isSubmitting = false;
  String? _selectedSubCategory;

  // --- Sub-category mapping ---
  final Map<String, List<String>> _subCategories = {
    'Road Issue': ['Pothole', 'Cracked Road', 'Uneven Surface', 'Other'],
    'Streetlight': ['Not Working', 'Flickering', 'On during day', 'Damaged Pole', 'Other'],
    'Drainage': ['Blocked Drain', 'Overflowing Gutter', 'Broken Cover', 'Water Logging', 'Other'],
    'Garbage': ['Bin not cleared', 'Garbage on street', 'Dead Animal', 'Other'],
  };

  @override
  void initState() {
    super.initState();
    _fetchLocationDetails();
  }
  
  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // --- Fetches device's current location and address using the LocationService ---
  Future<void> _fetchLocationDetails() async {
    try {
      final data = await _locationService.getCurrentLocation();
      if (mounted) {
        setState(() {
          _locationData = data;
          _isLocating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLocating = false);
        _showErrorSnackBar(e.toString());
      }
    }
  }

  // --- Opens image source selection (Camera/Gallery) ---
  Future<void> _pickImage() async {
    if (_imageFiles.length >= 3) {
      _showErrorSnackBar('You can only upload a maximum of 3 images.');
      return;
    }
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.camera, imageQuality: 70);
    if (image != null) {
      setState(() {
        _imageFiles.add(image);
      });
    }
  }
  
  void _removeImage(int index) {
    setState(() {
      _imageFiles.removeAt(index);
    });
  }

  // --- Uploads image(s) and creates complaint document ---
  Future<void> _submitComplaint() async {
    if (!_formKey.currentState!.validate()) return;
    
    // Conditionally check for images
    final bool isImageRequired = widget.category != 'Garbage' && widget.category != 'Streetlight';
    if (isImageRequired && _imageFiles.isEmpty) {
      _showErrorSnackBar('Please add at least one picture for this category.');
      return;
    }
    
    if (_locationData == null) {
      _showErrorSnackBar('Location not available. Please try again.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not logged in.');

      // 1. Upload all images to Firebase Storage in parallel
      List<String> imageUrls = [];
      if (_imageFiles.isNotEmpty) {
        final storageRef = FirebaseStorage.instance.ref();
        imageUrls = await Future.wait(_imageFiles.map((file) async {
          final imageRef = storageRef
              .child('complaint_images/${DateTime.now().toIso8601String()}_${file.name}');
          await imageRef.putFile(File(file.path));
          return await imageRef.getDownloadURL();
        }));
      }

      // 2. Create complaint in Firestore
      await FirebaseFirestore.instance.collection('complaints').add({
        'category': widget.category,
        'subCategory': _selectedSubCategory,
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'status': 'Pending',
        'createdAt': FieldValue.serverTimestamp(),
        'userId': user.uid,
        'userName': widget.userName,
        'userPhoneNo': user.phoneNumber,
        'location': _locationData!.address,
        'geopoint': GeoPoint(_locationData!.position.latitude, _locationData!.position.longitude),
        'imageUrls': imageUrls, // Use the new array field
        'afterImageUrl': '',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Complaint submitted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true); // Return true to indicate success
      }
    } catch (e) {
      _showErrorSnackBar('Failed to submit: $e');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isImageRequired = widget.category != 'Garbage' && widget.category != 'Streetlight';
    
    return Scaffold(
      appBar: AppBar(
        title: Text('Report ${widget.category}'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black87,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // --- Image Section ---
            _buildSectionTitle(isImageRequired ? 'Upload Photos' : 'Upload Photos (Optional)'),
            _buildImagePicker(),
            const SizedBox(height: 24),

            // --- Location Section ---
            _buildSectionTitle('Location Details'),
            _buildLocationCard(),
            const SizedBox(height: 24),

            // --- Details Section ---
            _buildSectionTitle('Complaint Details'),
            _buildDetailsCard(),
            const SizedBox(height: 32),

            // --- Submit Button ---
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submitComplaint,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
              ),
              child: _isSubmitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Submit Complaint', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  // --- Helper Widgets for Beautiful UI ---

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildImagePicker() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4)
          )
        ]
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ..._imageFiles.map((file) {
            final index = _imageFiles.indexOf(file);
            return Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(File(file.path), width: 80, height: 80, fit: BoxFit.cover),
                ),
                Positioned(
                  top: -4,
                  right: -4,
                  child: IconButton(
                    icon: const CircleAvatar(
                      backgroundColor: Colors.black54,
                      radius: 12,
                      child: Icon(Icons.close, color: Colors.white, size: 14)
                    ),
                    onPressed: () => _removeImage(index),
                  ),
                ),
              ],
            );
          }).toList(),
          if (_imageFiles.length < 3)
            InkWell(
              onTap: _pickImage,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!)
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined, color: Colors.grey[600]),
                      const SizedBox(height: 4),
                      Text('Add Photo', style: TextStyle(fontSize: 12, color: Colors.grey[700]))
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
  
  Widget _buildLocationCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            Icon(Icons.location_on, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Location', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
                  const SizedBox(height: 4),
                  _isLocating
                      ? const Text('Fetching location...')
                      : Text(_locationData?.address ?? 'Could not get location', style: TextStyle(color: Colors.grey[600])),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildDetailsCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            // --- New Sub-Category Dropdown ---
            DropdownButtonFormField<String>(
              value: _selectedSubCategory,
              decoration: InputDecoration(
                labelText: 'Select Sub-Category',
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              items: (_subCategories[widget.category] ?? []).map((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
              onChanged: (newValue) {
                setState(() {
                  _selectedSubCategory = newValue;
                });
              },
              validator: (value) => value == null ? 'Please select a sub-category' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Title / Heading',
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              validator: (value) => value!.trim().isEmpty ? 'Please enter a title' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: 'Description (Optional)',
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              maxLines: 4,
            ),
          ],
        ),
      ),
    );
  }

}

