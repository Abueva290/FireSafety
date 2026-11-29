// countLabel(1, 'product') -> "1 product"
// countLabel(3, 'unit')    -> "3 units"
String countLabel(int count, String word) =>
    '$count $word${count == 1 ? '' : 's'}';
