import 'package:connectivity_plus/connectivity_plus.dart';
import '../helpers/database_helper.dart';
import '../helpers/firestore_helper.dart';
import '../models/contact.dart';

class ContactRepository {
  final _dbHelper = DatabaseHelper();
  final _firestoreHelper = FirestoreHelper();

  // เช็คสถานะอินเทอร์เน็ต
  Future<bool> _isConnected() async {
    var connectivityResult = await (Connectivity().checkConnectivity());
    return connectivityResult != ConnectivityResult.none;
  }

  // 1. เพิ่มข้อมูล (Offline First Logic)
  Future<void> addContact(Contact contact) async {
    // 1.1 เซฟลง SQLite ก่อนเสมอ (เพื่อ UX ที่เร็ว)
    contact.isSynced = 0; 
    int localId = await _dbHelper.insertContact(contact);
    contact.id = localId; // อัปเดต ID กลับมา

    // 1.2 ถ้ามีเน็ต ให้ยิงขึ้น Firebase เลย
    if (await _isConnected()) {
      try {
        String firestoreId = await _firestoreHelper.addContactReturnId(contact);
        // อัปเดต SQLite ว่า Sync แล้ว
        await _dbHelper.updateSyncStatus(localId, firestoreId);
      } catch (e) {
        print("Auto Sync Failed: $e");
        // ถ้าพัง ไม่เป็นไร ข้อมูลอยู่ใน Local แล้ว รอ Sync ทีหลัง
      }
    }
  }

  // 2. แก้ไขข้อมูล
  Future<void> updateContact(Contact contact) async {
    // แก้ใน Local ก่อน และตั้งสถานะเป็น 0 (เผื่อแก้แล้วเน็ตหลุด)
    contact.isSynced = 0; 
    await _dbHelper.updateContact(contact);

    if (await _isConnected() && contact.firestoreId != null) {
      try {
        await _firestoreHelper.updateContact(contact);
        // ถ้าแก้บน Cloud สำเร็จ ก็กลับมาแก้สถานะเป็น 1
        await _dbHelper.updateSyncStatus(contact.id!, contact.firestoreId!);
      } catch (e) {
        print("Update Cloud Failed: $e");
      }
    }
  }

  // 3. ระบบ Sync แบบ Manual (กดปุ่ม)
  Future<void> syncData() async {
    if (await _isConnected()) {
      // ดึงรายการที่ค้างส่ง
      List<Contact> unsyncedList = await _dbHelper.getUnsyncedContacts();

      for (var contact in unsyncedList) {
        try {
          if (contact.firestoreId == null) {
            // กรณีเป็นการเพิ่มใหม่
            String firestoreId = await _firestoreHelper.addContactReturnId(contact);
            await _dbHelper.updateSyncStatus(contact.id!, firestoreId);
          } else {
            // กรณีเป็นการแก้ไข (ถ้ามี Logic นี้)
            await _firestoreHelper.updateContact(contact);
            await _dbHelper.updateSyncStatus(contact.id!, contact.firestoreId!);
          }
        } catch (e) {
          print("Sync Error item ${contact.name}: $e");
        }
      }
    }
  }

  Future<List<Contact>> getAllContacts() => _dbHelper.getContacts();

  // ฟังก์ชันลบข้อมูล (Delete Logic)
  Future<void> deleteContact(Contact contact) async {
    // 1. ลบออกจาก SQLite ก่อนทันที (เพื่อให้ User เห็นว่าหายไปเลย)
    if (contact.id != null) {
      await _dbHelper.deleteContact(contact.id!);
    }

    // 2. ถ้ามีเน็ต และข้อมูลนี้เคยซิงค์ขึ้น Cloud แล้ว (มี firestoreId) ให้ตามไปลบ
    if (await _isConnected() && contact.firestoreId != null) {
      try {
        await _firestoreHelper.deleteContact(contact.firestoreId!);
      } catch (e) {
        print("Delete Cloud Failed: $e");
        // กรณีนี้ข้อมูลในเครื่องหายแล้ว แต่บน Cloud ยังอยู่ (เรียกว่า Ghost data)
        // ในระบบจริงอาจต้องทำ Soft Delete (Mark as deleted) แทนการลบจริงในอนาคต
      }
    }
  }
}