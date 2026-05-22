# Dishcovery Critical Issues - Diagnosis & Fix Guide

## Issues to Fix

### 1. **Edit Changes Don't Display Without Sign Out/Sign In**
- **Symptom**: User edits recipe (e.g., changes ingredient), saves successfully, but UI doesn't update until app restart
- **Root Cause**: Recipe card state is not being refreshed after `ChefService.updateRecipe()` completes
- **Where to Look**: 
  - `lib/screens/chef_dashboard_screen.dart` - `_ManagingRecipeCard` state management
  - `lib/screens/home_screen.dart` - `_RecipeCard` edit dialog callback
- **Fix Approach**:
  - After edit dialog closes, trigger `setState()` on parent widget immediately
  - Use `.then()` callback on `showDialog()` to ensure state refresh happens
  - In `_ManagingRecipeCard`, add `didUpdateWidget()` to detect when recipe prop changes
  - Ensure `onChanged()` callback is called from edit handler to notify parent

### 2. **Delete Function Causes Black Screen Crash**
- **Symptom**: Tap delete from three-dot menu → black screen (app hangs/crashes)
- **Root Cause**: 
  - Either Firestore delete operation is failing silently
  - Or list is not being properly refreshed after deletion
  - Or error is thrown but not properly caught
- **Where to Look**:
  - `lib/services/chef_service.dart` - `deleteRecipe()` method
  - `lib/screens/chef_dashboard_screen.dart` - PopupMenuButton `onSelected` delete handler
  - Check if `onChanged()` callback is being invoked correctly
  - Check for unhandled exceptions in the delete flow
- **Fix Approach**:
  - Wrap delete operation in try-catch-finally
  - Call `onChanged()` BEFORE showing snackbar (to refresh list first)
  - Add error logging to see exact failure point
  - Verify Firestore delete permissions in `firestore.rules`
  - Check if recipe ID is valid before attempting delete

### 3. **Chef Dashboard Lost Recipe Images, Likes, and Comments**
- **Symptom**: Recipe cards in "Your Recipes" section show no images, no like button, no comment section
- **Root Cause**: 
  - `_ManagingRecipeCard` widget was simplified and lost image/like/comment UI elements
  - Recipe cards are missing `Image.network()` widget for imageUrl
  - Missing `PopupMenuButton` for like functionality
  - Missing comment section
- **Where to Look**:
  - `lib/screens/chef_dashboard_screen.dart` - `_ManagingRecipeCard` widget build method (around line 650-790)
  - Compare with original `_RecipeCard` in `home_screen.dart` to see what's missing
- **Fix Approach**:
  - Restore `Image.network()` widget to display recipe image
  - Add image error handling with placeholder/fallback
  - Restore like button/icon with comment count display
  - Add comment section below the recipe card (or at least show comment count)
  - Ensure recipe card has proper spacing and layout

## Step-by-Step Diagnostic Approach

1. **For Edit Issue**:
   - Open chef_dashboard_screen.dart
   - Find `_ManagingRecipeCard` class
   - Check if `didUpdateWidget()` is implemented to detect recipe changes
   - Look at edit PopupMenuButton handler - verify `.then()` callback calls `setState()`
   - Test: Edit recipe → check if UI updates immediately OR only after sign out/in

2. **For Delete Issue**:
   - Add console logging: `print('Delete started for recipe: $recipeId');`
   - Log before delete: `print('Calling ChefService.deleteRecipe()');`
   - Log after delete: `print('Delete completed, calling onChanged()');`
   - Add try-catch: `try { ... } catch(e) { print('Delete error: $e'); }`
   - Test: Delete recipe → watch console for where execution stops
   - Run: `flutter run -d chrome` and check browser console for JS errors

3. **For Dashboard UI Issue**:
   - Compare `_ManagingRecipeCard` build method with `_RecipeCard` in home_screen.dart
   - Identify missing widgets:
     - `ClipRRect` with `Image.network(imageUrl, fit: BoxFit.cover)`
     - Like button with heart icon and count
     - Comment count display
   - Copy missing UI elements from _RecipeCard to _ManagingRecipeCard
   - Verify card layout has `Column` with proper spacing

## Validation Checklist

After implementing fixes:

- [ ] Edit recipe text (e.g., ingredient name) → verify UI updates immediately without sign out
- [ ] Refresh app with `R` key → verify changes persisted to Firestore
- [ ] Delete recipe → verify it's removed from list immediately (no black screen)
- [ ] Refresh app → verify deleted recipe stays deleted
- [ ] Recipe cards in dashboard show: image, title, description, category, cook time, premium badge
- [ ] Like button visible and clickable on dashboard recipe cards
- [ ] Comment count visible (or comment icon showing interaction available)
- [ ] Three-dot menu still accessible on each recipe card

## Code Patterns to Use

### Edit with Immediate State Refresh
```dart
showDialog(...).then((_) {
  setState(() {
    // UI will rebuild with updated recipe from FutureBuilder
  });
});
```

### Delete with Error Handling
```dart
try {
  await ChefService.instance.deleteRecipe(recipeId);
  widget.onChanged();  // Call BEFORE snackbar
  if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Recipe deleted'))
    );
  }
} catch (e) {
  print('Delete error: $e');
  if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to delete: $e'))
    );
  }
}
```

### Recipe Card with Image
```dart
ClipRRect(
  borderRadius: BorderRadius.circular(12),
  child: Image.network(
    imageUrl,
    fit: BoxFit.cover,
    errorBuilder: (context, error, stackTrace) => 
      Container(color: Colors.grey[300]),
  ),
)
```
