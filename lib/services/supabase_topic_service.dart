import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/topic.dart';
import 'supabase_service.dart';

class SupabaseTopicService {
  static const String bundledHeartModelRef =
      'asset://realistic_human_heart.glb';
  static const String bundledBeatingHeartModelRef =
      'asset://beating-heart.glb';
  static const String bundledMagneticModelRef = 'asset://magnetic_field.glb';
  static const String bundledResistorModelRef = 'asset://10k_ohm_resistor.glb';
  Future<List<Topic>> fetchTopics() async {
    final rows = await SupabaseService.client
        .from('topics')
        .select()
        .order('name', ascending: true);

    final data = (rows as List)
        .map((item) => Topic.fromMap(Map<String, dynamic>.from(item)))
        .toList();
    return data;
  }

  Future<void> addTopic({
    required String name,
    required String description,
    required String modelUrl,
  }) async {
    await SupabaseService.client.from('topics').insert({
      'name': name.trim(),
      'description': description.trim(),
      'model_url': modelUrl.trim(),
    });
  }

  Future<void> updateTopic(Topic topic) async {
    await SupabaseService.client
        .from('topics')
        .update(topic.toMap())
        .eq('id', topic.id);
  }

  Future<void> deleteTopic(String topicId) async {
    await SupabaseService.client.from('topics').delete().eq('id', topicId);
  }

  Future<void> seedExampleTopics() async {
    final existing =
        await SupabaseService.client.from('topics').select('id').limit(1);

    if ((existing as List).isNotEmpty) {
      return;
    }

    await SupabaseService.client.from('topics').insert([
      {
        'name': 'Magnetic Field',
        'description': 'Explore magnetic lines and force direction.',
        'model_url': bundledMagneticModelRef,
      },
      {
        'name': 'Electric Field',
        'description': 'Understand electric force around charged bodies.',
        'model_url':
            'https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Models/master/2.0/MetalRoughSpheres/glTF-Binary/MetalRoughSpheres.glb',
      },
      {
        'name': 'Molecule (H2O)',
        'description': 'Visualize water molecule geometry in AR.',
        'model_url':
            'https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Models/master/2.0/WaterBottle/glTF-Binary/WaterBottle.glb',
      },
      {
        'name': 'Human Heart',
        'description': 'Inspect heart structure in an immersive format.',
        'model_url': bundledHeartModelRef,
      },
      {
        'name': 'Resistor',
        'description': 'Explore the structure and properties of a 10k ohm resistor.',
        'model_url': bundledResistorModelRef,
      }
    ]);
  }

  Future<String> uploadModelBytes({
    required Uint8List bytes,
    required String originalFileName,
  }) async {
    final cleanName =
        originalFileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final extension = _extractExtension(cleanName);
    final objectPath =
        'uploads/${DateTime.now().millisecondsSinceEpoch}_$cleanName';

    await SupabaseService.client.storage.from('models').uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            contentType: _contentTypeForExtension(extension),
            upsert: true,
          ),
        );

    return SupabaseService.client.storage
        .from('models')
        .getPublicUrl(objectPath);
  }

  static const String supportedModelExtensionsLabel = '.glb, .gltf';

  static bool isDirectGlbUrl(String value) {
    final parsed = Uri.tryParse(value.trim());
    if (parsed == null || !parsed.isAbsolute) {
      return false;
    }
    return parsed.path.toLowerCase().endsWith('.glb');
  }

  static bool isDirectGltfUrl(String value) {
    final parsed = Uri.tryParse(value.trim());
    if (parsed == null || !parsed.isAbsolute) {
      return false;
    }
    return parsed.path.toLowerCase().endsWith('.gltf');
  }

  static bool isSupportedModelUrl(String value) {
    return isDirectGlbUrl(value) ||
        isDirectGltfUrl(value) ||
        isAssetModelRef(value);
  }

  static String? modelExtensionFromUrl(String value) {
    if (isAssetModelRef(value)) {
      final assetPath = assetPathFromRef(value) ?? '';
      final lower = assetPath.toLowerCase();
      if (lower.endsWith('.glb')) {
        return '.glb';
      }
      if (lower.endsWith('.gltf')) {
        return '.gltf';
      }
      return null;
    }

    final parsed = Uri.tryParse(value.trim());
    if (parsed == null || !parsed.isAbsolute) {
      return null;
    }
    final path = parsed.path.toLowerCase();
    if (path.endsWith('.glb')) {
      return '.glb';
    }
    if (path.endsWith('.gltf')) {
      return '.gltf';
    }
    return null;
  }

  static bool isAssetModelRef(String value) {
    final trimmed = value.trim();
    if (!trimmed.startsWith('asset://')) {
      return false;
    }

    final path = assetPathFromRef(trimmed);
    if (path == null || path.isEmpty) {
      return false;
    }

    final lower = path.toLowerCase();
    return lower.endsWith('.glb') || lower.endsWith('.gltf');
  }

  static String? assetPathFromRef(String value) {
    final trimmed = value.trim();
    if (!trimmed.startsWith('asset://')) {
      return null;
    }
    final path = trimmed.substring('asset://'.length).trim();
    return path.isEmpty ? null : path;
  }

  static bool isSketchfabPageUrl(String value) {
    final parsed = Uri.tryParse(value.trim());
    if (parsed == null || !parsed.isAbsolute) {
      return false;
    }
    return parsed.host.contains('sketchfab.com') &&
        parsed.path.toLowerCase().contains('/3d-models/');
  }

  static String _extractExtension(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.gltf')) {
      return '.gltf';
    }
    if (lower.endsWith('.glb')) {
      return '.glb';
    }
    return '';
  }

  static String _contentTypeForExtension(String extension) {
    if (extension == '.gltf') {
      return 'model/gltf+json';
    }
    if (extension == '.glb') {
      return 'model/gltf-binary';
    }
    return 'application/octet-stream';
  }
}
