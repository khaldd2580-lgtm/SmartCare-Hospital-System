import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class BedHistoryScreen extends StatelessWidget {
  const BedHistoryScreen({super.key});

  static const Color primary = Color(0xFF087F78);
  static const Color navy = Color(0xFF172B4D);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FA),
      appBar: AppBar(
        title: const Text('Bed History'),
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('bedHistory')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load bed history'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final records = snapshot.data?.docs ?? [];

          if (records.isEmpty) {
            return const Center(child: Text('No history records found'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            itemBuilder: (context, index) {
              final data = records[index].data();

              final bedNumber = data['bedNumber'] ?? 'Unknown Bed';
              final oldStatus = data['oldStatus'] ?? 'Unknown';
              final newStatus = data['newStatus'] ?? 'Unknown';
              final source = data['source'] ?? 'Unknown';

              final timestamp = data['createdAt'];
              String date = 'Date unavailable';

              if (timestamp is Timestamp) {
                date = timestamp.toDate().toLocal().toString();
                date = date.substring(0, 16);
              }

              return Card(
                color: Colors.white,
                elevation: 1,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.bed, color: primary, size: 26),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              bedNumber.toString(),
                              style: const TextStyle(
                                color: navy,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Text('Previous Status: $oldStatus'),
                      const SizedBox(height: 6),
                      Text(
                        'New Status: $newStatus',
                        style: const TextStyle(
                          color: primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Source: $source',
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Date: $date',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
