/// Identitas akun di bawah nama, mis. `@budi · NIM 1301`.
///
/// Akun lama bisa belum punya NIM. Akun yang sudah dihapus tidak punya
/// keduanya, sehingga hasilnya `null`.
String? accountIdentity(String? username, String? nim) {
  final parts = [
    if (username != null && username.isNotEmpty) '@$username',
    if (nim != null && nim.isNotEmpty) 'NIM $nim',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
