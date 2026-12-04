import 'package:equatable/equatable.dart';

class ContactModel extends Equatable {
  final String id;
  final String name;
  final String phoneNumber;
  final String? email;
  final String source; // 'local' | 'device'

  const ContactModel({
    required this.id,
    required this.name,
    required this.phoneNumber,
    this.email,
    this.source = 'local',
  });

  String get initial => name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'K';

  ContactModel copyWith({
    String? id,
    String? name,
    String? phoneNumber,
    String? email,
    String? source,
  }) {
    return ContactModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      source: source ?? this.source,
    );
  }

  @override
  List<Object?> get props => [id, name, phoneNumber, email, source];
}

