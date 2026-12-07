import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
// Assuming you have an AppShell widget for your main app structure
import 'package:nagarsetu/appshell.dart';

// Enum to manage the current state of the authentication flow
enum AuthStep { phoneInput, otpInput, profileCompletion }

// --- The Authentication Screen ---
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Form state management
  AuthStep _currentStep = AuthStep.phoneInput;
  bool _isLoading = false;

  // Controllers for text fields
  final _phoneController = TextEditingController();
  final _nameController = TextEditingController();
  final _otpController = TextEditingController();

  // State for OTP flow
  String? _verificationId;

  @override
  void dispose() {
    _phoneController.dispose();
    _nameController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  // --- Step 1: Verify Phone Number ---
  Future<void> _sendOtp() async {
    if (_phoneController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter a phone number.');
      return;
    }
    setState(() => _isLoading = true);

    await _auth.verifyPhoneNumber(
      phoneNumber: '+91${_phoneController.text.trim()}',
      verificationCompleted: (PhoneAuthCredential credential) {},
      verificationFailed: (FirebaseAuthException e) {
        setState(() => _isLoading = false);
        _showErrorSnackBar('Verification failed: ${e.message}');
      },
      codeSent: (String verificationId, int? resendToken) {
        setState(() {
          _verificationId = verificationId;
          _isLoading = false;
          _currentStep = AuthStep.otpInput; // Move to OTP screen
        });
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _verificationId = verificationId;
      },
    );
  }

  // --- Step 2: Sign in with OTP and Check User Existence ---
  Future<void> _verifyOtpAndSignIn() async {
    if (_otpController.text.isEmpty || _verificationId == null) {
      _showErrorSnackBar('Please enter the OTP.');
      return;
    }
    setState(() => _isLoading = true);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: _otpController.text.trim(),
      );
      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;

      if (user != null) {
        // Check if user document exists in Firestore
        final userDoc =
            await _firestore.collection('users').doc(user.uid).get();

        if (userDoc.exists) {
          // Existing user: Navigate directly to the main app
          _navigateToAppShell();
        } else {
          // New user: Show profile completion form
          setState(() {
            _isLoading = false;
            _currentStep = AuthStep.profileCompletion;
          });
        }
      }
    } on FirebaseAuthException catch (e) {
      _showErrorSnackBar('Failed to sign in: ${e.message}');
    } finally {
      if (mounted && _currentStep != AuthStep.profileCompletion) {
        setState(() => _isLoading = false);
      }
    }
  }

  // --- Step 3: Create User Document and Navigate ---
  Future<void> _completeProfileAndNavigate() async {
    if (_nameController.text.trim().isEmpty) {
      _showErrorSnackBar('Please enter your name.');
      return;
    }
    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      _showErrorSnackBar('An error occurred. Please try again.');
      setState(() => _isLoading = false);
      return;
    }

    try {
      // Create the user document in Firestore
      await _firestore.collection('users').doc(user.uid).set({
        'name': _nameController.text.trim(),
        'phone': user.phoneNumber,
        'createdAt': FieldValue.serverTimestamp(),
        'uid': user.uid,
      });
      // Also update the display name in Firebase Auth
      await user.updateDisplayName(_nameController.text.trim());

      _navigateToAppShell();
    } catch (e) {
      _showErrorSnackBar('Failed to save profile: $e');
      setState(() => _isLoading = false);
    }
  }

  void _navigateToAppShell() {
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        CupertinoPageRoute(builder: (context) => const AppShell()),
        (Route<dynamic> route) => false,
      );
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  // --- UI Building Methods ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                const SizedBox(height: 48),
                _buildForm(),
                const SizedBox(height: 24),
                _buildActionButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    String title;
    String subtitle;
    switch (_currentStep) {
      case AuthStep.phoneInput:
        title = 'Welcome!';
        subtitle = 'Enter your phone number to log in or sign up.';
        break;
      case AuthStep.otpInput:
        title = 'Verify Phone';
        subtitle = 'Enter the OTP sent to ${_phoneController.text}';
        break;
      case AuthStep.profileCompletion:
        title = 'Complete Your Profile';
        subtitle = 'Please enter your name to continue.';
        break;
    }

    return Column(
      children: [
        Icon(
          Icons.location_city,
          size: 60,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 24),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _buildForm() {
    switch (_currentStep) {
      case AuthStep.phoneInput:
        return _buildTextField(
          controller: _phoneController,
          icon: Icons.phone_outlined,
          hintText: 'Phone Number',
          keyboardType: TextInputType.phone,
        );
      case AuthStep.otpInput:
        return _buildTextField(
          controller: _otpController,
          icon: Icons.password_outlined,
          hintText: 'Enter 6-Digit OTP',
          keyboardType: TextInputType.number,
        );
      case AuthStep.profileCompletion:
        return _buildTextField(
          controller: _nameController,
          icon: Icons.person_outline,
          hintText: 'Full Name',
        );
    }
  }

  Widget _buildActionButton() {
    String buttonText;
    VoidCallback onPressed;
    switch (_currentStep) {
      case AuthStep.phoneInput:
        buttonText = 'Send OTP';
        onPressed = _sendOtp;
        break;
      case AuthStep.otpInput:
        buttonText = 'Verify & Continue';
        onPressed = _verifyOtpAndSignIn;
        break;
      case AuthStep.profileCompletion:
        buttonText = 'Complete Profile';
        onPressed = _completeProfileAndNavigate;
        break;
    }

    return ElevatedButton(
      onPressed: _isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      child: _isLoading
          ? const SizedBox(
              height: 20,
              width: 20,
              child:
                  CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : Text(
              buttonText,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
    );
  }

  Widget _buildTextField(
      {required TextEditingController controller,
      required IconData icon,
      required String hintText,
      TextInputType? keyboardType}) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: Icon(icon, color: Colors.grey[500]),
        filled: true,
        fillColor: Colors.grey[100],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

