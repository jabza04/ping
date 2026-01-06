import 'package:flutter/material.dart';
import '../repositories/contact_repository.dart';
import '../models/contact.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repository = ContactRepository();

  final TextEditingController _searchController = TextEditingController();
  List<Contact> _allContacts = [];
  List<Contact> _filteredContacts = [];

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadContacts();

    _searchController.addListener(() {
      _runFilter(_searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final contacts = await _repository.getAllContacts();
      setState(() {
        _allContacts = contacts;
        _filteredContacts = contacts;
      });
    } catch (e) {
      setState(() {
        _error = 'โหลดรายชื่อไม่สำเร็จ: $e';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _runFilter(String keyword) {
    final q = keyword.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() => _filteredContacts = List<Contact>.from(_allContacts));
      return;
    }

    setState(() {
      _filteredContacts = _allContacts.where((c) {
        return c.name.toLowerCase().contains(q) ||
            c.phoneNumber.toLowerCase().contains(q);
      }).toList();
    });
  }

  Future<void> _refreshAndSync() async {
    try {
      await _repository.syncData();
    } catch (_) {
      // sync fail ก็ยังให้ refresh list ต่อได้
    }
    await _loadContacts();
  }

  Future<void> _delete(Contact contact) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ลบรายชื่อ?'),
        content: Text('ต้องการลบ "${contact.name}" ใช่ไหม'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ลบ'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await _repository.deleteContact(contact);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ลบแล้ว')),
      );
      await _loadContacts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ลบไม่สำเร็จ: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts (Offline-First)'),
        actions: [
          IconButton(
            tooltip: 'Sync',
            icon: const Icon(Icons.sync),
            onPressed: _refreshAndSync,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Search',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshAndSync,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : (_error != null)
                      ? ListView(
                          children: [
                            const SizedBox(height: 120),
                            Center(child: Text(_error!)),
                            const SizedBox(height: 12),
                            Center(
                              child: OutlinedButton(
                                onPressed: _loadContacts,
                                child: const Text('ลองใหม่'),
                              ),
                            ),
                          ],
                        )
                      : (_filteredContacts.isEmpty)
                          ? ListView(
                              children: const [
                                SizedBox(height: 120),
                                Center(child: Text('ยังไม่มีรายชื่อ')),
                              ],
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              itemCount: _filteredContacts.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final c = _filteredContacts[index];
                                return Dismissible(
                                  key: ValueKey(c.id ?? c.firestoreId ?? c.name),
                                  direction: DismissDirection.endToStart,
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 16),
                                    color: Colors.red,
                                    child: const Icon(Icons.delete,
                                        color: Colors.white),
                                  ),
                                  confirmDismiss: (_) async {
                                    await _delete(c);
                                    return false; // เราลบเองแล้ว ไม่ให้ Dismissible ลบซ้ำ
                                  },
                                  child: ListTile(
                                    title: Text(c.name),
                                    subtitle: Text(c.phoneNumber),
                                    leading: Icon(
                                      c.isSynced == 1
                                          ? Icons.cloud_done
                                          : Icons.cloud_off,
                                    ),
                                    onTap: () {
                                      Navigator.pushNamed(
                                        context,
                                        '/view_person',
                                        arguments: c,
                                      ).then((_) => _loadContacts());
                                    },
                                    trailing: IconButton(
                                      icon: const Icon(Icons.edit),
                                      onPressed: () {
                                        Navigator.pushNamed(
                                          context,
                                          '/edit_person',
                                          arguments: c,
                                        ).then((_) => _loadContacts());
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () {
          Navigator.pushNamed(context, '/add_person')
              .then((_) => _loadContacts());
        },
      ),
    );
  }
}
