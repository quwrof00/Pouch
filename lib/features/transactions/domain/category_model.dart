
class ExpenseCategory {
  final String id;
  final String name;
  final String iconName;
  final int colorValue;
  final bool isDefault;
  final int sortOrder;

  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.iconName,
    required this.colorValue,
    this.isDefault = true,
    this.sortOrder = 0,
  });
}
