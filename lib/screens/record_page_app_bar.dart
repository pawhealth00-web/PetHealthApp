import 'package:flutter/material.dart';

/// Shared record header. PetDetailPage already provides the back action.
AppBar buildRecordPageAppBar({
  required String title,
  required VoidCallback onHistory,
}) {
  const green = Color(0xFF1F5B46);
  return AppBar(
    automaticallyImplyLeading: false,
    backgroundColor: Colors.white,
    foregroundColor: green,
    elevation: 0,
    centerTitle: true,
    title: Text(
      title,
      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
    ),
    actions: [
      IconButton(
        tooltip: '歷史紀錄',
        onPressed: onHistory,
        icon: const Icon(Icons.history, size: 30),
      ),
      const SizedBox(width: 8),
    ],
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(2),
      child: Divider(height: 2, thickness: 2, color: Color(0xFFE9F0EC)),
    ),
  );
}
