/// First name for greetings
/// Keeps short prefixes
String firstName(String fullName) {
  final List<String> parts = fullName.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return fullName.trim();
  if (parts.first.endsWith('.') && parts.length > 1) {
    return '${parts[0]} ${parts[1]}';
  }
  return parts.first;
}