import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AiPredictionsScreen extends StatefulWidget {
  const AiPredictionsScreen({super.key});

  @override
  State<AiPredictionsScreen> createState() => _AiPredictionsScreenState();
}

class _AiPredictionsScreenState extends State<AiPredictionsScreen> {
  // Android Emulator: use http://10.0.2.2:5000
  // Chrome on the same computer: use http://127.0.0.1:5000
  static const String apiUrl = 'http://127.0.0.1:5000';

  bool loading = true;
  String? error;
  String mode = 'DEMO';
  String message = '';
  int trainingDays = 0;
  List<dynamic> predictions = [];

  @override
  void initState() {
    super.initState();
    loadPredictions();
  }

  Future<void> loadPredictions() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final response = await http
          .get(Uri.parse('$apiUrl/api/predictions'))
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (data['success'] != true) {
        throw Exception(data['message'] ?? 'Prediction failed');
      }

      if (!mounted) return;

      setState(() {
        mode = data['mode']?.toString() ?? 'DEMO';
        message = data['message']?.toString() ?? '';
        trainingDays = (data['training_days'] as num?)?.toInt() ?? 0;
        predictions = data['predictions'] as List<dynamic>? ?? [];
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FA),
      appBar: AppBar(
        title: const Text('AI Predictions'),
        backgroundColor: const Color(0xFF087F78),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: loadPredictions,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh predictions',
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 55, color: Colors.red),
                    const SizedBox(height: 12),
                    const Text(
                      'Could not connect to AI server',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: loadPredictions,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: loadPredictions,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _summaryCard(),
                  const SizedBox(height: 16),
                  const Text(
                    'Forecast Overview',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF172B4D),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (predictions.isEmpty)
                    _emptyCard()
                  else
                    ...predictions.map(
                      (item) => _predictionCard(item as Map<String, dynamic>),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _summaryCard() {
    final isAi = mode == 'AI';

    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: Color(0xFF087F78),
                  size: 30,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'AI Bed Demand Forecast',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(
                  label: Text(mode),
                  backgroundColor: isAi
                      ? Colors.green.shade100
                      : Colors.orange.shade100,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Training days: $trainingDays'),
            const SizedBox(height: 10),
            Text(message, style: const TextStyle(color: Colors.black54)),
          ],
        ),
      ),
    );
  }

  Widget _predictionCard(Map<String, dynamic> item) {
    final occupied = (item['predicted_occupied'] as num?)?.toInt() ?? 0;
    final total = (item['total_beds'] as num?)?.toInt() ?? 0;
    final rate = (item['occupancy_rate'] as num?)?.toDouble() ?? 0;
    final date = item['date']?.toString() ?? '';

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              date,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Text('Predicted Occupied Beds: $occupied / $total'),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: (rate / 100).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: Colors.grey.shade200,
              color: const Color(0xFF087F78),
              borderRadius: BorderRadius.circular(10),
            ),
            const SizedBox(height: 8),
            Text(
              'Occupancy Rate: ${rate.toStringAsFixed(1)}%',
              style: const TextStyle(
                color: Color(0xFF087F78),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyCard() {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.analytics_outlined,
              size: 48,
              color: Colors.orange,
            ),
            const SizedBox(height: 12),
            const Text(
              'No forecasts available yet',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'More historical data is required to generate AI forecasts.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
