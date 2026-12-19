class UserModel {
  final int id;
  final String nama;
  final String email;
  final bool emailVerified;

  const UserModel({
    required this.id,
    required this.nama,
    required this.email,
    this.emailVerified = false,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: int.parse(json['id'].toString()),
      nama: json['nama'].toString(),
      email: json['email'].toString(),
      emailVerified: json['emailVerified'] == true,
    );
  }
}
