import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'auth_service.dart';
import 'config.dart';
import 'crud_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final service = CrudService();
  final auth = AuthService();
  final nameCtrl = TextEditingController();
  final qtyCtrl = TextEditingController();

  bool showFavoritesOnly = false; // the Favorite filter

  @override
  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    super.dispose();
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ---------------- DELETE ----------------
  void confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete item'),
        content: const Text('Are you sure you want to delete this item?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              service.deleteItem(id);
              Navigator.pop(ctx);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // ---------------- CREATE ----------------
  void openAddDialog() {
    nameCtrl.clear();
    qtyCtrl.clear();
    File? selectedImageFile;
    String? selectedImageUrl;
    bool uploading = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Add Item'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Quantity'),
                ),
                const SizedBox(height: 12),
                if (selectedImageFile != null)
                  Image.file(selectedImageFile!, height: 100),
                TextButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          setDialog(() => uploading = true);
                          try {
                            final picked = await service.pickImageForAddItem();
                            if (picked != null) {
                              setDialog(() {
                                selectedImageFile = picked.file;
                                selectedImageUrl = picked.url;
                              });
                            }
                          } catch (e) {
                            _msg('Image upload failed. Check your Cloudinary name and preset.');
                          } finally {
                            setDialog(() => uploading = false);
                          }
                        },
                  icon: const Icon(Icons.image),
                  label: Text(uploading ? 'Uploading...' : 'Pick Image'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: uploading
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final qty = int.tryParse(qtyCtrl.text.trim());
                      if (name.isEmpty || qty == null) {
                        _msg('Please enter a name and a valid quantity.');
                        return;
                      }
                      await service.addItemWithImage(
                          name, qty, selectedImageUrl ?? '');
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- UPDATE ----------------
  void openEditDialog(DocumentSnapshot item) {
    final data = item.data() as Map<String, dynamic>;
    nameCtrl.text = data['name'] ?? '';
    qtyCtrl.text = (data['quantity'] ?? 0).toString();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final qty = int.tryParse(qtyCtrl.text.trim());
              if (name.isEmpty || qty == null) {
                _msg('Please enter a name and a valid quantity.');
                return;
              }
              await service.updateItem(item.id, name, qty);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  // ---------------- UI ----------------
  Widget itemTile(DocumentSnapshot item) {
    final data = item.data() as Map<String, dynamic>;
    final String imageUrl = (data['image_url'] ?? '') as String;
    final bool isFav = data['isFavorite'] == true;

    return Card(
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 56,
            height: 56,
            child: imageUrl.isEmpty
                ? Container(
                    color: Colors.grey.shade300,
                    child: const Icon(Icons.image_not_supported),
                  )
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.broken_image),
                  ),
          ),
        ),
        title: Text(data['name'] ?? ''),
        subtitle: Text('Quantity: ${data['quantity'] ?? 0}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: isFav ? 'Remove favorite' : 'Add to favorites',
              icon: Icon(
                isFav ? Icons.favorite : Icons.favorite_border,
                color: Colors.red,
              ),
              onPressed: () => service.setFavorite(item.id, !isFav),
            ),
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.blue),
              onPressed: () => openEditDialog(item),
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => confirmDelete(item.id),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Firebase CRUD - $lastname'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => auth.signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          // FAVORITE FILTER
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: !showFavoritesOnly,
                  onSelected: (_) => setState(() => showFavoritesOnly = false),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.favorite, size: 16, color: Colors.red),
                  label: const Text('Favorites'),
                  selected: showFavoritesOnly,
                  onSelected: (_) => setState(() => showFavoritesOnly = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: service.getItems(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Could not load items.'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                var docs = snapshot.data!.docs;
                if (showFavoritesOnly) {
                  docs = docs
                      .where((d) =>
                          (d.data() as Map<String, dynamic>)['isFavorite'] ==
                          true)
                      .toList();
                }

                if (docs.isEmpty) {
                  return Center(
                    child: Text(showFavoritesOnly
                        ? 'No favorite items yet.'
                        : 'No items yet. Tap + to add one.'),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: docs.length,
                  itemBuilder: (context, index) => itemTile(docs[index]),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        onPressed: openAddDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}