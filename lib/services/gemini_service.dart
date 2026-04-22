import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class GeminiService {
  static const String baseUrl =
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent";

  static Future<String> generateSchedule(
    List<Map<String, dynamic>> tasks, {
    String startTime = "08:00",
  }) async {
    try {
      final apiKey = dotenv.env['GEMINI_API_KEY'];

      if (apiKey == null) {
        throw Exception("API KEY tidak ditemukan di .env");
      }

      final prompt = _buildPrompt(tasks, startTime: startTime);
      final url = Uri.parse('$baseUrl?key=$apiKey');

      final requestBody = {
        "contents": [
          {
            "parts": [
              {"text": prompt}
            ]
          }
        ],
        "generationConfig": {
          "temperature": 0.75,
          "topK": 40,
          "topP": 0.95,
          "maxOutputTokens": 2048
        }
      };

      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(requestBody),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final text = data["candidates"]?[0]?["content"]?["parts"]?[0]?["text"];
        return text ?? "Tidak ada hasil dari AI.";
      } else {
        final errorMsg = data["error"]?["message"] ?? "Unknown error";

        if (response.statusCode == 429) {
          throw Exception("Quota habis (429): $errorMsg");
        } else if (response.statusCode == 401) {
          throw Exception("API key salah (401)");
        } else if (response.statusCode == 400) {
          throw Exception("Bad request (400): $errorMsg");
        }

        throw Exception("Error ${response.statusCode}: $errorMsg");
      }
    } catch (e) {
      throw Exception("Gagal generate jadwal: $e");
    }
  }

  static String _buildPrompt(
    List<Map<String, dynamic>> tasks, {
    required String startTime,
  }) {
    final sorted = List<Map<String, dynamic>>.from(tasks);
    final order = {"Tinggi": 0, "Sedang": 1, "Rendah": 2};

    sorted.sort((a, b) =>
        (order[a['priority']] ?? 2).compareTo(order[b['priority']] ?? 2));

    final taskList = sorted.map((e) {
      final emoji = e['priority'] == 'Tinggi'
          ? '🔴'
          : e['priority'] == 'Sedang'
              ? '🟡'
              : '🟢';

      return "- $emoji ${e['name']} (${e['duration']} menit)";
    }).join("\n");

    return """
Buatkan jadwal harian dari jam $startTime WIB.

Tugas:
$taskList

Format:
- Tabel waktu
- Tambahkan istirahat
- Bahasa Indonesia
""";
  }
}