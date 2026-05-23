import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/admin_models.dart';

class AdminService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Chef Applications
  static Future<List<ChefApplication>> getPendingChefApplications() async {
    try {
      final snapshot = await _firestore
          .collection('chef_applications')
          .where('status', isEqualTo: 'pending')
          .get();

      final applications = snapshot.docs
          .map((doc) => ChefApplication.fromMap(doc.data(), doc.id))
          .toList();

      applications.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
      return applications;
    } catch (e) {
      throw Exception('Failed to fetch chef applications: $e');
    }
  }

  static Future<void> approveChefApplication(String applicationId, String uid) async {
    try {
      await _firestore.collection('chef_applications').doc(applicationId).update({
        'status': 'approved',
      });
      await _firestore.collection('users').doc(uid).update({
        'role': 'chef',
      });
      await _firestore.collection('notifications').add({
        'recipientId': uid,
        'actorId': '',
        'actorName': 'Dishcovery Admin',
        'type': 'application_approved',
        'message': 'Your chef application has been approved. You are now a verified chef.',
        'isRead': false,
        'createdAt': Timestamp.now(),
      });
    } catch (e) {
      throw Exception('Failed to approve chef application: $e');
    }
  }

  static Future<void> rejectChefApplication(String applicationId) async {
    try {
      final applicationDoc = await _firestore.collection('chef_applications').doc(applicationId).get();
      final recipientUid = applicationDoc.data()?['uid'] as String? ?? '';

      await _firestore.collection('chef_applications').doc(applicationId).update({
        'status': 'rejected',
      });
      if (recipientUid.isNotEmpty) {
        await _firestore.collection('notifications').add({
          'recipientId': recipientUid,
          'actorId': '',
          'actorName': 'Dishcovery Admin',
          'type': 'application_rejected',
          'message': 'Your chef application has been rejected. Please submit another application with updated details.',
          'isRead': false,
          'createdAt': Timestamp.now(),
        });
      }
    } catch (e) {
      throw Exception('Failed to reject chef application: $e');
    }
  }

  // Reported Content
  static Future<List<ReportedContent>> getPendingReports() async {
    try {
      final snapshot = await _firestore
          .collection('reported_content')
          .where('status', isEqualTo: 'pending')
          .get();

      final reports = snapshot.docs
          .map((doc) => ReportedContent.fromMap(doc.data(), doc.id))
          .toList();

      reports.sort((a, b) => b.reportedAt.compareTo(a.reportedAt));
      return reports;
    } catch (e) {
      throw Exception('Failed to fetch reported content: $e');
    }
  }

  static Future<void> removeContent(String reportId, String contentId) async {
    try {
      await _firestore.collection('reported_content').doc(reportId).update({
        'status': 'removed',
      });
      await _firestore.collection('recipes').doc(contentId).delete();
    } catch (e) {
      throw Exception('Failed to remove content: $e');
    }
  }

  static Future<void> dismissReport(String reportId) async {
    try {
      await _firestore.collection('reported_content').doc(reportId).update({
        'status': 'reviewed',
      });
    } catch (e) {
      throw Exception('Failed to dismiss report: $e');
    }
  }

  // Transactions
  static Future<List<AdminTransaction>> getAllTransactions() async {
    try {
      final snapshot = await _firestore
          .collection('transactions')
          .orderBy('date', descending: true)
          .limit(50)
          .get();

      return snapshot.docs
          .map((doc) => AdminTransaction.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch transactions: $e');
    }
  }

  static Future<Map<String, dynamic>> getTransactionStats() async {
    try {
      final commissionRate = await getCommissionRate();
      final snapshot = await _firestore.collection('transactions').get();
      double totalAdminRevenue = 0;
      int completedCount = 0;

      for (var doc in snapshot.docs) {
        final transaction = AdminTransaction.fromMap(doc.data(), doc.id);
        if (transaction.status == 'completed') {
          final revenue = transaction.adminCommission > 0
              ? transaction.adminCommission
              : transaction.amount * (commissionRate / 100);
          totalAdminRevenue += revenue;
          completedCount++;
        }
      }

      return {
        'totalAmount': totalAdminRevenue,
        'completedTransactions': completedCount,
        'totalTransactions': snapshot.docs.length,
        'commissionRate': commissionRate,
      };
    } catch (e) {
      throw Exception('Failed to fetch transaction stats: $e');
    }
  }

  static Future<double> getCommissionRate() async {
    try {
      final doc = await _firestore.collection('platform_settings').doc('commission').get();
      return (doc.data()?['rate'] ?? 15).toDouble();
    } catch (e) {
      throw Exception('Failed to fetch commission rate: $e');
    }
  }

  static Future<void> updateCommissionRate(double rate) async {
    try {
      await _firestore.collection('platform_settings').doc('commission').set({
        'rate': rate,
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to update commission rate: $e');
    }
  }

  static Future<Map<String, dynamic>> getPlatformAnalytics() async {
    try {
      final usersSnapshot = await _firestore.collection('users').get();
      final recipesSnapshot = await _firestore.collection('recipes').get();
      final transactionsSnapshot = await _firestore.collection('transactions').get();
      final chefSnapshot = await _firestore.collection('users').where('role', isEqualTo: 'chef').get();

      final stats = await getTransactionStats();

      return {
        'totalUsers': usersSnapshot.docs.length,
        'totalChefs': chefSnapshot.docs.length,
        'totalRecipes': recipesSnapshot.docs.length,
        'totalTransactions': transactionsSnapshot.docs.length,
        'totalRevenue': stats['totalAmount'],
        'completedTransactions': stats['completedTransactions'],
      };
    } catch (e) {
      throw Exception('Failed to fetch platform analytics: $e');
    }
  }
}
