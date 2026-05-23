import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chef_models.dart';
import '../models/admin_models.dart';

class ChefService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Public recipe browse
  static Future<List<Recipe>> getPublicRecipes({
    String category = 'All',
    String search = '',
  }) async {
    try {
      final snapshot = await _firestore
          .collection('recipes')
          .orderBy('createdAt', descending: true)
          .get();

      final recipes = snapshot.docs
          .map((doc) => Recipe.fromMap(doc.data(), doc.id))
          .toList();

      return recipes.where((recipe) {
        final isCategoryMatch = category == 'All' || recipe.category == category;
        final query = search.toLowerCase();
        final matchesSearch = query.isEmpty ||
            recipe.title.toLowerCase().contains(query) ||
            recipe.description.toLowerCase().contains(query) ||
            recipe.chefName.toLowerCase().contains(query);
        return isCategoryMatch && matchesSearch;
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch recipes: $e');
    }
  }

  static Future<List<Recipe>> getChefRecipes(String chefId) async {
    try {
      final snapshot = await _firestore
          .collection('recipes')
          .where('chefId', isEqualTo: chefId)
          .get();

      final recipes = snapshot.docs
          .map((doc) => Recipe.fromMap(doc.data(), doc.id))
          .toList();

      recipes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return recipes;
    } catch (e) {
      throw Exception('Failed to fetch chef recipes: $e');
    }
  }

  static Future<void> createRecipe({
    required String chefId,
    required String chefName,
    required String title,
    required String description,
    required String imageUrl,
    required String category,
    required List<String> ingredients,
    required List<String> instructions,
    required List<String> stepPhotos,
    required double cookTime,
    required int servings,
    bool isPremium = false,
    double? premiumPrice,
  }) async {
    try {
      // Create the recipe data
      final recipeData = {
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
        'rating': 0.0,
        'reviewCount': 0,
        'isPremium': isPremium,
        'premiumPrice': premiumPrice ?? 0.0,
        'createdAt': FieldValue.serverTimestamp(),
        'likes': 0,
        'likedBy': <String>[],
        'comments': <Map<String, dynamic>>[],
      };
      
      // Add to Firestore
      await _firestore.collection('recipes').add(recipeData);
    } catch (e) {
      throw Exception('Failed to create recipe: $e');
    }
  }

  static Future<void> updateRecipe(
    String recipeId, {
    required String title,
    required String description,
    required String imageUrl,
    required String category,
    required List<String> ingredients,
    required List<String> instructions,
    required List<String> stepPhotos,
    required double cookTime,
    required int servings,
    required bool isPremium,
    double? premiumPrice,
  }) async {
    try {
      await _firestore.collection('recipes').doc(recipeId).update({
        'title': title,
        'description': description,
        'imageUrl': imageUrl,
        'category': category,
        'ingredients': ingredients,
        'instructions': instructions,
        'stepPhotos': stepPhotos,
        'cookTime': cookTime,
        'servings': servings,
        'isPremium': isPremium,
        'premiumPrice': premiumPrice,
      });
    } catch (e) {
      throw Exception('Failed to update recipe: $e');
    }
  }

  static Future<void> deleteRecipe(String recipeId) async {
    try {
      await _firestore.collection('recipes').doc(recipeId).delete();
    } catch (e) {
      throw Exception('Failed to delete recipe: $e');
    }
  }

  static Future<void> togglePremiumRecipe(
    String recipeId,
    bool isPremium,
    double? price,
  ) async {
    try {
      await _firestore.collection('recipes').doc(recipeId).update({
        'isPremium': isPremium,
        'premiumPrice': isPremium ? price : null,
      });
    } catch (e) {
      throw Exception('Failed to toggle premium recipe: $e');
    }
  }
  static Future<void> toggleLike(String recipeId, String userId) async {
    try {
      final docRef = _firestore.collection('recipes').doc(recipeId);
      await _firestore.runTransaction((transaction) async {
        final doc = await transaction.get(docRef);
        if (!doc.exists) throw Exception('Recipe not found');
        final data = doc.data()!;
        final likedBy = List<String>.from(data['likedBy'] ?? []);
        final likes = data['likes'] ?? 0;
        if (likedBy.contains(userId)) {
          // Unlike — remove notification
          likedBy.remove(userId);
          transaction.update(docRef, {'likedBy': likedBy, 'likes': likes - 1});
        } else {
          // Like — add notification for recipe owner
          likedBy.add(userId);
          transaction.update(docRef, {'likedBy': likedBy, 'likes': likes + 1});

          final recipeOwnerId = data['chefId'] as String? ?? '';
          final recipeTitle = data['title'] as String? ?? 'a recipe';
          // Don't notify yourself
          if (recipeOwnerId.isNotEmpty && recipeOwnerId != userId) {
            // Get actor name outside transaction
            final actorDoc =
                await _firestore.collection('users').doc(userId).get();
            final actorName = actorDoc.data()?['displayName'] as String? ??
                actorDoc.data()?['email'] as String? ??
                'Someone';
            await _firestore.collection('notifications').add({
              'recipientId': recipeOwnerId,
              'actorId': userId,
              'actorName': actorName,
              'type': 'like',
              'recipeId': recipeId,
              'recipeTitle': recipeTitle,
              'isRead': false,
              'createdAt': Timestamp.now(),
            });
          }
        }
      });
    } catch (e) {
      throw Exception('Failed to toggle like: $e');
    }
  }

  static Future<void> addComment(String recipeId, String userId,
      String userName, String text) async {
    try {
      final comment = {
        'userId': userId,
        'userName': userName,
        'text': text,
        'timestamp': Timestamp.now(),
      };
      await _firestore.collection('recipes').doc(recipeId).update({
        'comments': FieldValue.arrayUnion([comment]),
      });

      // Write notification to recipe owner
      final recipeDoc =
          await _firestore.collection('recipes').doc(recipeId).get();
      if (recipeDoc.exists) {
        final recipeOwnerId =
            recipeDoc.data()?['chefId'] as String? ?? '';
        final recipeTitle =
            recipeDoc.data()?['title'] as String? ?? 'a recipe';
        if (recipeOwnerId.isNotEmpty && recipeOwnerId != userId) {
          await _firestore.collection('notifications').add({
            'recipientId': recipeOwnerId,
            'actorId': userId,
            'actorName': userName,
            'type': 'comment',
            'recipeId': recipeId,
            'recipeTitle': recipeTitle,
            'commentText': text,
            'isRead': false,
            'createdAt': Timestamp.now(),
          });
        }
      }
    } catch (e) {
      throw Exception('Failed to add comment: $e');
    }
  }
  static Future<List<Recipe>> getPurchasedRecipes(String userId) async {
    try {
      final transactionSnapshot = await _firestore
          .collection('transactions')
          .where('userId', isEqualTo: userId)
          .where('status', isEqualTo: 'completed')
          .get();

      final recipeIds = transactionSnapshot.docs
          .map((doc) => doc.data()['recipeId'] as String?)
          .whereType<String>()
          .toSet()
          .toList();

      if (recipeIds.isEmpty) return [];

      final recipes = await Future.wait(recipeIds.map((recipeId) async {
        final doc = await _firestore.collection('recipes').doc(recipeId).get();
        if (!doc.exists) return null;
        return Recipe.fromMap(doc.data()!, doc.id);
      }));

      return recipes.whereType<Recipe>().toList();
    } catch (e) {
      throw Exception('Failed to fetch purchased recipes: $e');
    }
  }

  // Earnings
  static Future<ChefEarnings> getChefEarnings(String chefId) async {
    try {
      final doc = await _firestore.collection('chef_earnings').doc(chefId).get();

      if (!doc.exists) {
        return ChefEarnings(
          chefId: chefId,
          totalEarnings: 0,
          monthlyEarnings: 0,
          recipeSales: 0,
          premiumSales: 0,
          lastUpdated: DateTime.now(),
        );
      }

      return ChefEarnings.fromMap(doc.data() ?? {}, chefId);
    } catch (e) {
      throw Exception('Failed to fetch chef earnings: $e');
    }
  }

  static Future<List<AdminTransaction>> getChefTransactions(String chefId) async {
    try {
      final snapshot = await _firestore
          .collection('transactions')
          .where('chefId', isEqualTo: chefId)
          .get();

      final transactions = <AdminTransaction>[];
      for (final doc in snapshot.docs) {
        try {
          transactions.add(AdminTransaction.fromMap(doc.data(), doc.id));
        } catch (_) {
          // Skip malformed transaction records to avoid breaking the entire view.
        }
      }

      transactions.sort((a, b) => b.date.compareTo(a.date));
      return transactions;
    } catch (e) {
      throw Exception('Failed to fetch chef transactions: $e');
    }
  }

  static Future<List<AdminTransaction>> getUserTransactions(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('transactions')
          .where('userId', isEqualTo: userId)
          .get();

      final transactions = <AdminTransaction>[];
      for (final doc in snapshot.docs) {
        try {
          transactions.add(AdminTransaction.fromMap(doc.data(), doc.id));
        } catch (_) {
          // Skip malformed transaction records to avoid breaking the entire view.
        }
      }

      transactions.sort((a, b) => b.date.compareTo(a.date));
      return transactions;
    } catch (e) {
      throw Exception('Failed to fetch user transactions: $e');
    }
  }
}
