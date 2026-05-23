import 'package:cloud_firestore/cloud_firestore.dart';

class UserService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Creates a user profile in Firestore when a user registers
  static Future<void> createUserProfile({
    required String uid,
    required String email,
    String? displayName,
    String role = 'user',
  }) async {
    try {
      await _firestore.collection('users').doc(uid).set({
        'uid': uid,
        'email': email,
        'displayName': displayName ?? '',
        'photoUrl': '',
        'role': role,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to create user profile: $e');
    }
  }

  /// Updates the user's profile picture URL in Firestore
  static Future<void> updateUserProfilePhoto(String uid, String photoUrl) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'photoUrl': photoUrl,
      });
    } catch (e) {
      throw Exception('Failed to update user profile photo: $e');
    }
  }

  /// Gets the user profile from Firestore
  static Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      return doc.data();
    } catch (e) {
      throw Exception('Failed to get user profile: $e');
    }
  }

  /// Gets the user role from Firestore
  static Future<String> getUserRole(String uid, {String? email}) async {
    try {
      final profile = await getUserProfile(uid);
      final role = (profile?['role'] as String?)?.toLowerCase() ?? '';
      if (role.isNotEmpty) {
        return role;
      }
      final normalizedEmail = email?.toLowerCase();
      if (normalizedEmail == 'admin@dishcovery.com') {
        return 'admin';
      }
      return 'user';
    } catch (e) {
      // If there's an error getting the profile, fallback to admin email detection
      final normalizedEmail = email?.toLowerCase();
      if (normalizedEmail == 'admin@dishcovery.com') {
        return 'admin';
      }
      return 'user';
    }
  }

  /// Updates the user role (for admin use)
  static Future<void> updateUserRole(String uid, String newRole) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'role': newRole,
      });
    } catch (e) {
      throw Exception('Failed to update user role: $e');
    }
  }

  /// Submit a verified chef application with supporting documentation
  static Future<void> submitChefApplication({
    required String uid,
    required String name,
    required String email,
    required String bio,
    required String validIdUrl,
    required String credentialsUrl,
    required List<String> sampleRecipeUrls,
  }) async {
    try {
      await _firestore.collection('chef_applications').add({
        'uid': uid,
        'name': name,
        'email': email,
        'bio': bio,
        'validIdUrl': validIdUrl,
        'credentialsUrl': credentialsUrl,
        'sampleRecipeUrls': sampleRecipeUrls,
        'status': 'pending',
        'appliedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to submit chef application: $e');
    }
  }

  /// Gets the current chef application status for a user
  static Future<Map<String, dynamic>?> getChefApplicationStatus(String uid) async {
    try {
      final snapshot = await _firestore
          .collection('chef_applications')
          .where('uid', isEqualTo: uid)
          .get();

      if (snapshot.docs.isEmpty) {
        return null;
      }

      final sorted = snapshot.docs.toList()
        ..sort((a, b) {
          final aTs = (a.data()['appliedAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTs = (b.data()['appliedAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bTs.compareTo(aTs);
        });

      return sorted.first.data();
    } catch (e) {
      throw Exception('Failed to fetch chef application status: $e');
    }
  }
}
