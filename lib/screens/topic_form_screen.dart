import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/topic.dart';
import '../services/supabase_topic_service.dart';
import '../services/wiki_service.dart';

class TopicFormScreen extends StatefulWidget {
  const TopicFormScreen({
    super.key,
    required this.title,
    required this.onSubmit,
    this.initialTopic,
  });

  final String title;
  final Topic? initialTopic;
  final Future<void> Function(
    String name,
    String description,
    String modelUrl,
  ) onSubmit;

  @override
  State<TopicFormScreen> createState() => _TopicFormScreenState();
}

class _TopicFormScreenState extends State<TopicFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final SupabaseTopicService _topicService = SupabaseTopicService();
  final WikiService _wikiService = WikiService();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _modelUrlController;

  bool _saving = false;
  bool _uploading = false;
  bool _fetchingWiki = false;

  bool get _isAddMode => widget.initialTopic == null;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.initialTopic?.name ?? '');
    _descriptionController =
        TextEditingController(text: widget.initialTopic?.description ?? '');
    _modelUrlController =
        TextEditingController(text: widget.initialTopic?.modelUrl ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _modelUrlController.dispose();
    super.dispose();
  }

  Future<void> _saveTopic() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.onSubmit(
        _nameController.text,
        _descriptionController.text,
        _modelUrlController.text,
      );

      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not save topic. Please try again.')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _uploadLocalModel() async {
    setState(() => _uploading = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.custom,
        allowedExtensions: const ['glb', 'gltf'],
        withData: true,
      );

      final file = result?.files.first;
      if (file == null) {
        return;
      }

      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('Could not read selected model file data.');
      }

      final fileName =
          file.name.trim().isEmpty ? 'model.glb' : file.name.trim();
      final uploadedUrl = await _topicService.uploadModelBytes(
        bytes: Uint8List.fromList(bytes),
        originalFileName: fileName,
      );

      if (!mounted) {
        return;
      }

      _modelUrlController.text = uploadedUrl;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Model uploaded and URL attached.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  void _useBundledHeartModel() {
    _modelUrlController.text = SupabaseTopicService.bundledHeartModelRef;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bundled heart model selected.')),
    );
  }

  void _useBundledBeatingHeartModel() {
    _modelUrlController.text = SupabaseTopicService.bundledBeatingHeartModelRef;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bundled beating-heart model selected.')),
    );
  }

  void _useBundledMagneticModel() {
    _modelUrlController.text = SupabaseTopicService.bundledMagneticModelRef;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bundled magnetic field model selected.')),
    );
  }

  void _useBundledResistorModel() {
    _modelUrlController.text = SupabaseTopicService.bundledResistorModelRef;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bundled resistor model selected.')),
    );
  }

  Future<void> _fetchFromWikipedia() async {
    final topicName = _nameController.text.trim();
    if (topicName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter topic name first.')),
      );
      return;
    }

    setState(() => _fetchingWiki = true);
    try {
      final summary = await _wikiService.fetchSummary(topicName);
      if (!mounted) {
        return;
      }

      if (summary.startsWith('No Wikipedia summary')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No Wikipedia result found.')),
        );
        return;
      }

      _descriptionController.text = _extractOverview(summary);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Description filled from Wikipedia.')),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to fetch from Wikipedia.')),
      );
    } finally {
      if (mounted) {
        setState(() => _fetchingWiki = false);
      }
    }
  }

  String _extractOverview(String wikiText) {
    final lines = wikiText
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      return wikiText;
    }

    final overviewIndex = lines.indexOf('Overview');
    if (overviewIndex >= 0 && overviewIndex + 1 < lines.length) {
      return lines[overviewIndex + 1];
    }

    final firstContent = lines.firstWhere(
      (line) => line != 'Highlights' && !line.startsWith('Source:'),
      orElse: () => wikiText,
    );
    return firstContent;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF2F7FB), Color(0xFFEAF3FA)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Topic Details',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Name and description shown on topic card.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF5A6F83),
                            ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _nameController,
                        decoration:
                            const InputDecoration(labelText: 'Topic Name'),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a topic name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descriptionController,
                        decoration:
                            const InputDecoration(labelText: 'Description'),
                        maxLines: 3,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a short description';
                          }
                          return null;
                        },
                      ),
                      if (_isAddMode) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: (_saving || _uploading || _fetchingWiki)
                              ? null
                              : _fetchFromWikipedia,
                          icon: _fetchingWiki
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.auto_awesome),
                          label: Text(
                            _fetchingWiki
                                ? 'Fetching from Wikipedia...'
                                : 'Fetch Description from Wikipedia',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Model Source',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4FAF8),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFD2E8E2)),
                        ),
                        child: const Text(
                          'Best results: use a direct .glb URL. You can also use .gltf (works best when it is self-contained). For bundled local assets use asset://filename.glb (example: asset://realistic_human_heart.glb).',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _modelUrlController,
                        decoration: const InputDecoration(
                          labelText: '3D Model URL / Asset Ref',
                          hintText: 'https://.../your-model.glb',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter or upload a model URL';
                          }

                          final modelUrl = value.trim();
                          if (SupabaseTopicService.isSketchfabPageUrl(
                              modelUrl)) {
                            return 'Sketchfab page link detected. Use direct model URL or upload locally.';
                          }

                          if (!SupabaseTopicService.isSupportedModelUrl(
                              modelUrl)) {
                            return 'Use direct URL ending with ${SupabaseTopicService.supportedModelExtensionsLabel} or asset://filename.glb';
                          }

                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed:
                            (_saving || _uploading) ? null : _uploadLocalModel,
                        icon: _uploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.upload_file_rounded),
                        label: Text(_uploading
                            ? 'Uploading Model...'
                            : 'Upload GLB/GLTF from Device'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: (_saving || _uploading)
                            ? null
                            : _useBundledHeartModel,
                        icon: const Icon(Icons.favorite_outline),
                        label: const Text('Use Bundled Heart Model'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: (_saving || _uploading)
                            ? null
                            : _useBundledBeatingHeartModel,
                        icon: const Icon(Icons.monitor_heart_outlined),
                        label: const Text('Use Bundled Beating-Heart Model'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: (_saving || _uploading)
                            ? null
                            : _useBundledMagneticModel,
                        icon: const Icon(Icons.auto_graph),
                        label: const Text('Use Bundled Magnetic Model'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: (_saving || _uploading)
                            ? null
                            : _useBundledResistorModel,
                        icon: const Icon(Icons.settings_input_component_outlined),
                        label: const Text('Use Bundled Resistor Model'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (_saving || _uploading) ? null : _saveTopic,
                  child: Text(_saving ? 'Saving...' : 'Save Topic'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
