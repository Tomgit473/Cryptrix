import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static bool _initialized = false;
  static const String _defaultSupabaseUrl =
      'https://qgvfpurarsiofkqfuxxm.supabase.co';
  static const String _defaultSupabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InFndmZwdXJhcnNpb2ZrcWZ1eHhtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzU1NTMxNDIsImV4cCI6MjA5MTEyOTE0Mn0.fxJ910810n-bzx1o68uZtmZuU9GwTIiRthword3p2Jk';

  static Future<void> initRequired() async {
    if (_initialized) {
      return;
    }

    const envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const envSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    final supabaseUrl =
        envSupabaseUrl.isNotEmpty ? envSupabaseUrl : _defaultSupabaseUrl;
    final supabaseAnonKey = envSupabaseAnonKey.isNotEmpty
        ? envSupabaseAnonKey
        : _defaultSupabaseAnonKey;

    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw Exception(
        'Missing Supabase credentials. Set defaults in supabase_service.dart or run with --dart-define=SUPABASE_URL=... and --dart-define=SUPABASE_ANON_KEY=...',
      );
    }

    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
    _initialized = true;
  }

  static SupabaseClient get client {
    if (!_initialized) {
      throw Exception('Supabase is not initialized.');
    }
    return Supabase.instance.client;
  }
}
