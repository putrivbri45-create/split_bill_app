import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/database_service.dart';
import '../domain/models/contact_model.dart';

abstract class ContactRepository {
  Future<List<ContactModel>> getSavedContacts();
  Future<ContactModel> saveContact({
    required String name,
    required String phoneNumber,
    String? email,
    String source = 'local',
  });
  Future<List<ContactModel>> importDeviceContacts();
}

class ContactRepositoryImpl implements ContactRepository {
  final DatabaseService _db = DatabaseService.instance;
  final Uuid _uuid = const Uuid();

  static final List<ContactModel> _fallbackContacts = [
    const ContactModel(
      id: 'cnt-andi',
      name: 'Andi Pratama',
      phoneNumber: '0812-1111-2222',
      email: 'andi@splitbill.id',
    ),
    const ContactModel(
      id: 'cnt-budi',
      name: 'Budi Santoso',
      phoneNumber: '0813-3333-4444',
      email: 'budi@splitbill.id',
    ),
    const ContactModel(
      id: 'cnt-citra',
      name: 'Citra Lestari',
      phoneNumber: '0812-5555-6666',
      email: 'citra@splitbill.id',
    ),
    const ContactModel(
      id: 'cnt-dimas',
      name: 'Dimas Wijaya',
      phoneNumber: '0813-7777-8888',
      email: 'dimas@splitbill.id',
    ),
    const ContactModel(
      id: 'cnt-ani',
      name: 'Ani',
      phoneNumber: '0812-9988-7766',
      email: 'ani@splitbill.id',
    ),
    const ContactModel(
      id: 'cnt-dian',
      name: 'Dian',
      phoneNumber: '0812-7788-9900',
      email: 'dian@splitbill.id',
    ),
  ];

  @override
  Future<List<ContactModel>> getSavedContacts() async {
    if (_db.isConfigured) {
      try {
        final rows = await _db.query(
          'SELECT id, name, phone_number, email, source FROM saved_contacts ORDER BY name ASC;',
        );
        if (rows.isNotEmpty) {
          return rows.map((r) {
            return ContactModel(
              id: r[0].toString(),
              name: r[1].toString(),
              phoneNumber: r[2]?.toString() ?? '-',
              email: r[3]?.toString(),
              source: r[4]?.toString() ?? 'local',
            );
          }).toList();
        }
      } catch (e) {
        debugPrint('Error loading saved contacts: $e');
      }
    }
    return List.from(_fallbackContacts);
  }

  @override
  Future<ContactModel> saveContact({
    required String name,
    required String phoneNumber,
    String? email,
    String source = 'local',
  }) async {
    final trimmedName = name.trim();
    final trimmedPhone = phoneNumber.trim();
    final id = 'cnt-${_uuid.v4().substring(0, 8)}';
    final now = DateTime.now().toIso8601String();

    final contact = ContactModel(
      id: id,
      name: trimmedName,
      phoneNumber: trimmedPhone,
      email: email?.trim(),
      source: source,
    );

    if (!_fallbackContacts.any((c) => c.phoneNumber == trimmedPhone && c.name == trimmedName)) {
      _fallbackContacts.add(contact);
    }

    if (_db.isConfigured) {
      try {
        await _db.executeParams(
          'INSERT OR IGNORE INTO saved_contacts (id, name, phone_number, email, source, created_at) VALUES (\$1, \$2, \$3, \$4, \$5, \$6);',
          [id, trimmedName, trimmedPhone, email?.trim(), source, now],
        );
      } catch (e) {
        debugPrint('Error saving contact: $e');
      }
    }

    return contact;
  }

  @override
  Future<List<ContactModel>> importDeviceContacts() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) {
      return [];
    }

    final status = await FlutterContacts.permissions.request(PermissionType.read);
    if (status != PermissionStatus.granted && status != PermissionStatus.limited) {
      throw Exception('Izin akses kontak ditolak.');
    }

    final rawContacts = await FlutterContacts.getAll(
      properties: {
        ContactProperty.name,
        ContactProperty.phone,
        ContactProperty.email,
      },
    );

    final List<ContactModel> imported = [];
    for (final c in rawContacts) {
      final displayName = (c.displayName ?? '').trim();
      final phone = c.phones.isNotEmpty ? c.phones.first.number.trim() : '';
      if (displayName.isEmpty || phone.isEmpty) continue;
      final email = c.emails.isNotEmpty ? c.emails.first.address.trim() : null;

      final saved = await saveContact(
        name: displayName,
        phoneNumber: phone,
        email: email,
        source: 'device',
      );
      imported.add(saved);
    }
    return imported;
  }
}

