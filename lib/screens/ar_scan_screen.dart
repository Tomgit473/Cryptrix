import 'package:flutter/material.dart';

import '../models/topic.dart';
import '../services/supabase_topic_service.dart';
import '../services/wiki_service.dart';
import 'ar_viewer_screen.dart';

class ARScanScreen extends StatefulWidget {
  const ARScanScreen({super.key, required this.topic});

  final Topic topic;

  @override
  State<ARScanScreen> createState() => _ARScanScreenState();
}

class _ARScanScreenState extends State<ARScanScreen> {
  final WikiService _wikiService = WikiService();

  bool _loadingWiki = true;
  String _wikiText = '';

  @override
  void initState() {
    super.initState();
    _loadWiki();
  }

  Future<void> _loadWiki() async {
    final text = await _wikiService.fetchSummary(widget.topic.name);
    if (!mounted) {
      return;
    }

    setState(() {
      _wikiText = text;
      _loadingWiki = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Topic Information')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF2F7FB), Color(0xFFEAF3FA)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: const Color(0x141A9E8D),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.auto_stories_rounded),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.topic.name,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                widget.topic.description,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: const Color(0xFF4A6074)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'AR Quick Tips',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 8),
                        Text(
                            '1. Move phone slowly so AR can detect a floor or table.'),
                        Text(
                            '2. Tap on a detected surface to place the model.'),
                        Text('3. Drag model with one finger to move it.'),
                        Text('4. Use two-finger twist gesture to rotate naturally.'),
                        Text('5. Use the zoom bar to zoom in or zoom out.'),
                        Text('6. Use Reset AR and AR ON/OFF from bottom controls if tracking drifts.'),
                        Text('7. Best model format: .glb. Also supports .gltf.'),
                        Text(
                            '8. Heart topics support model switching (normal/beating) in AR view.'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _loadingWiki
                          ? const Center(child: CircularProgressIndicator())
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Wikipedia Information',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: SingleChildScrollView(
                                    child: Text(
                                      _wikiText,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(height: 1.45),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ARViewerScreen(topic: widget.topic),
                        ),
                      );
                    },
                    icon: const Icon(Icons.view_in_ar),
                    label: Text(
                      'Open AR Camera (${SupabaseTopicService.supportedModelExtensionsLabel})',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
