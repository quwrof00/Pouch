import 'package:flutter/material.dart';

IconData categoryIconFromName(String name) {
  switch (name) {
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'directions_car':
      return Icons.directions_car_rounded;
    case 'shopping_bag':
      return Icons.shopping_bag_rounded;
    case 'movie':
      return Icons.movie_rounded;
    case 'receipt_long':
      return Icons.receipt_long_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'favorite':
      return Icons.favorite_rounded;
    case 'autorenew':
      return Icons.autorenew_rounded;
    default:
      return Icons.category_rounded;
  }
}
