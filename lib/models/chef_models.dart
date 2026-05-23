import 'package:cloud_firestore/cloud_firestore.dart';

class Recipe {
  final String id;
  final String chefId;
  final String chefName;
  final String title;
  final String description;
  final String imageUrl;
  final String category;
  final List<String> ingredients;
  final List<String> instructions;
  final List<String> stepPhotos;
  final double cookTime; // in minutes
  final int servings;
  final double rating;
  final int reviewCount;
  final bool isPremium;
  final double? premiumPrice;
  final DateTime createdAt;
  final int likes;
  final List<String> likedBy;
  final List<Map<String, dynamic>> comments;

  Recipe({
    required this.id,
    required this.chefId,
    required this.chefName,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.category,
    required this.ingredients,
    required this.instructions,
    required this.stepPhotos,
    required this.cookTime,
    required this.servings,
    required this.rating,
    required this.reviewCount,
    required this.isPremium,
    this.premiumPrice,
    required this.createdAt,
    this.likes = 0,
    this.likedBy = const [],
    this.comments = const [],
  });

  factory Recipe.fromMap(Map<String, dynamic> data, String id) {
    return Recipe(
      id: id,
      chefId: data['chefId'] ?? '',
      chefName: data['chefName'] ?? '',
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      category: data['category'] ?? 'Food',
      ingredients: List<String>.from(data['ingredients'] ?? []),
      instructions: List<String>.from(data['instructions'] ?? []),
      stepPhotos: List<String>.from(data['stepPhotos'] ?? []),
      cookTime: (data['cookTime'] ?? 0).toDouble(),
      servings: data['servings'] ?? 1,
      rating: (data['rating'] ?? 0).toDouble(),
      reviewCount: data['reviewCount'] ?? 0,
      isPremium: data['isPremium'] ?? false,
      premiumPrice: data['premiumPrice'] != null ? (data['premiumPrice']).toDouble() : null,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      likes: data['likes'] ?? 0,
      likedBy: List<String>.from(data['likedBy'] ?? []),
      comments: List<Map<String, dynamic>>.from(data['comments'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'chefId': chefId,
      'chefName': chefName,
      'title': title,
      'description': description,
      'imageUrl': imageUrl,
      'category': category,
      'ingredients': ingredients,
      'instructions': instructions,
      'stepPhotos': stepPhotos,
      'cookTime': cookTime,
      'servings': servings,
      'rating': rating,
      'reviewCount': reviewCount,
      'isPremium': isPremium,
      'premiumPrice': premiumPrice,
      'createdAt': Timestamp.fromDate(createdAt),
      'likes': likes,
      'likedBy': likedBy,
      'comments': comments,
    };
  }
}

class ChefEarnings {
  final String chefId;
  final double totalEarnings;
  final double monthlyEarnings;
  final int recipeSales;
  final int premiumSales;
  final DateTime lastUpdated;

  ChefEarnings({
    required this.chefId,
    required this.totalEarnings,
    required this.monthlyEarnings,
    required this.recipeSales,
    required this.premiumSales,
    required this.lastUpdated,
  });

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      return int.tryParse(value) ?? double.tryParse(value)?.toInt() ?? 0;
    }
    return 0;
  }

  static DateTime _toDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }

  factory ChefEarnings.fromMap(Map<String, dynamic> data, String chefId) {
    return ChefEarnings(
      chefId: chefId,
      totalEarnings: _toDouble(data['totalEarnings']),
      monthlyEarnings: _toDouble(data['monthlyEarnings']),
      recipeSales: _toInt(data['recipeSales']),
      premiumSales: _toInt(data['premiumSales']),
      lastUpdated: _toDate(data['lastUpdated']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'totalEarnings': totalEarnings,
      'monthlyEarnings': monthlyEarnings,
      'recipeSales': recipeSales,
      'premiumSales': premiumSales,
      'lastUpdated': Timestamp.fromDate(lastUpdated),
    };
  }
}
