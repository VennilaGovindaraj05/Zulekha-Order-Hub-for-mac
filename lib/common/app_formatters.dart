class AppFormatters {
  AppFormatters._();
  static String money(double value) => '£${value.toStringAsFixed(2)}';
}
