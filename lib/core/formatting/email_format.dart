/// "parent@gmail.com" -> "p•••t@gmail.com": enough for the parent to recognise
/// the address, without showing all of it on the child's phone.
String maskEmail(String email) {
  final at = email.indexOf('@');
  if (at <= 0) return email;
  final name = email.substring(0, at);
  final shown = name.length <= 2
      ? name[0]
      : '${name[0]}•••${name[name.length - 1]}';
  return '$shown${email.substring(at)}';
}
