import 'package:cloud_firestore/cloud_firestore.dart';

class ChefApplication {
  final String id;
  final String uid;
  final String name;
  final String email;
  final String bio;
  final String validIdUrl;
  final String credentialsUrl;
  final List<String> sampleRecipeUrls;
  final String status; // "pending", "approved", "rejected"
  final DateTime appliedAt;

  ChefApplication({
    required this.id,
    required this.uid,
    required this.name,
    required this.email,
    required this.bio,
    required this.validIdUrl,
    required this.credentialsUrl,
    required this.sampleRecipeUrls,
    required this.status,
    required this.appliedAt,
  });

  factory ChefApplication.fromMap(Map<String, dynamic> data, String id) {
    return ChefApplication(
      id: id,
      uid: data['uid'] ?? '',
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      bio: data['bio'] ?? '',
      validIdUrl: data['validIdUrl'] ?? '',
      credentialsUrl: data['credentialsUrl'] ?? '',
      sampleRecipeUrls: List<String>.from(data['sampleRecipeUrls'] ?? []),
      status: data['status'] ?? 'pending',
      appliedAt: (data['appliedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'bio': bio,
      'validIdUrl': validIdUrl,
      'credentialsUrl': credentialsUrl,
      'sampleRecipeUrls': sampleRecipeUrls,
      'status': status,
      'appliedAt': Timestamp.fromDate(appliedAt),
    };
  }
}

class ReportedContent {
  final String id;
  final String contentId;
  final String contentType; // "recipe", "review", etc.
  final String title;
  final String reason;
  final String reportedBy;
  final int reportCount;
  final DateTime reportedAt;
  final String status; // "pending", "reviewed", "removed"

  ReportedContent({
    required this.id,
    required this.contentId,
    required this.contentType,
    required this.title,
    required this.reason,
    required this.reportedBy,
    required this.reportCount,
    required this.reportedAt,
    required this.status,
  });

  factory ReportedContent.fromMap(Map<String, dynamic> data, String id) {
    return ReportedContent(
      id: id,
      contentId: data['contentId'] ?? '',
      contentType: data['contentType'] ?? 'recipe',
      title: data['title'] ?? '',
      reason: data['reason'] ?? '',
      reportedBy: data['reportedBy'] ?? '',
      reportCount: data['reportCount'] ?? 1,
      reportedAt: (data['reportedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status'] ?? 'pending',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'contentId': contentId,
      'contentType': contentType,
      'title': title,
      'reason': reason,
      'reportedBy': reportedBy,
      'reportCount': reportCount,
      'reportedAt': Timestamp.fromDate(reportedAt),
      'status': status,
    };
  }
}

class AdminTransaction {
  final String id;
  final String chefId;
  final String chefName;
  final String userId;
  final String userName;
  final String recipeId;
  final String recipeTitle;
  final double amount;
  final double adminCommission;
  final double chefEarnings;
  final String type; // "recipe_sale", "premium_purchase", "refund"
  final String status; // "completed", "pending", "failed"
  final DateTime date;

  AdminTransaction({
    required this.id,
    required this.chefId,
    required this.chefName,
    required this.userId,
    required this.userName,
    required this.recipeId,
    required this.recipeTitle,
    required this.amount,
    required this.adminCommission,
    required this.chefEarnings,
    required this.type,
    required this.status,
    required this.date,
  });

  factory AdminTransaction.fromMap(Map<String, dynamic> data, String id) {
    return AdminTransaction(
      id: id,
      chefId: data['chefId'] ?? '',
      chefName: data['chefName'] ?? '',
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      recipeId: data['recipeId'] ?? '',
      recipeTitle: data['recipeTitle'] ?? '',
      amount: (data['amount'] ?? 0).toDouble(),
      type: data['type'] ?? 'recipe_sale',
      adminCommission: (data['adminCommission'] ?? 0).toDouble(),
      chefEarnings: (data['chefEarnings'] ?? 0).toDouble(),
      status: data['status'] ?? 'completed',
      date: (data['createdAt'] as Timestamp?)?.toDate() ??
            (data['date'] as Timestamp?)?.toDate() ??
            DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'chefId': chefId,
      'chefName': chefName,
      'userId': userId,
      'userName': userName,
      'recipeId': recipeId,
      'recipeTitle': recipeTitle,
      'amount': amount,
      'adminCommission': adminCommission,
      'chefEarnings': chefEarnings,
      'type': type,
      'status': status,
      'date': Timestamp.fromDate(date),
    };
  }
}
