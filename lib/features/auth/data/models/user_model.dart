import 'dart:convert';

class UserModel {
  final int id;
  final String name;
  final String phone;
  final String? email;
  final String kycStatus;
  final String? avatar;

  const UserModel({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    required this.kycStatus,
    this.avatar,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id:        json['id'],
      name:      json['name'],
      phone:     json['phone'],
      email:     json['email'],
      kycStatus: json['kyc_status'],
      avatar:    json['avatar'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id':         id,
      'name':       name,
      'phone':      phone,
      'email':      email,
      'kyc_status': kycStatus,
      'avatar':     avatar,
    };
  }

  String toJsonString() => jsonEncode(toJson());

  static UserModel fromJsonString(String jsonString) {
    return UserModel.fromJson(jsonDecode(jsonString));
  }
}