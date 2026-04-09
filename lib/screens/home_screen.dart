import 'package:flutter/material.dart';

import '../models/topic.dart';
import '../services/supabase_topic_service.dart';
import '../widgets/topic_card.dart';
import 'ar_scan_screen.dart';
import 'topic_form_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final SupabaseTopicService _topicService = SupabaseTopicService();
  final TextEditingController _searchController = TextEditingController();

  List<Topic> _topics = <Topic>[];
  bool _loading = true;
  String? _errorMessage;
  String _selectedCategory = 'All';

  static const List<String> _categories = <String>[
    'All',
    'Physics',
    'Chemistry',
    'Biology',
    'Earth Science',
    'General',
  ];

  @override
  void initState() {
    super.initState();
    _loadTopics();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Topic> get _filteredTopics {
    final query = _searchController.text.trim().toLowerCase();

    return _topics.where((topic) {
      final category = _inferCategory(topic);
      final categoryMatches =
          _selectedCategory == 'All' || category == _selectedCategory;
      if (!categoryMatches) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      return topic.name.toLowerCase().contains(query) ||
          topic.description.toLowerCase().contains(query) ||
          category.toLowerCase().contains(query);
    }).toList();
  }

  String _inferCategory(Topic topic) {
    final haystack = '${topic.name} ${topic.description}'.toLowerCase();

    const physicsKeywords = <String>[
      'magnet',
      'field',
      'force',
      'electric',
      'electronic',
      'resistor',
      'circuit',
      'ohm',
      'motion',
      'wave',
      'energy',
      'gravity',
    ];
    const chemistryKeywords = <String>[
      'molecule',
      'atom',
      'chemical',
      'reaction',
      'acid',
      'base',
      'compound',
      'bond',
    ];
    const biologyKeywords = <String>[
      'heart',
      'cell',
      'dna',
      'organ',
      'human',
      'blood',
      'brain',
      'plant',
    ];
    const earthKeywords = <String>[
      'earth',
      'planet',
      'solar',
      'sun',
      'moon',
      'volcano',
      'climate',
      'geology',
    ];

    if (physicsKeywords.any(haystack.contains)) {
      return 'Physics';
    }
    if (chemistryKeywords.any(haystack.contains)) {
      return 'Chemistry';
    }
    if (biologyKeywords.any(haystack.contains)) {
      return 'Biology';
    }
    if (earthKeywords.any(haystack.contains)) {
      return 'Earth Science';
    }
    return 'General';
  }

  Future<void> _loadTopics() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final data = await _topicService.fetchTopics();
      if (!mounted) {
        return;
      }
      setState(() {
        _topics = data;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _openAddTopic() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TopicFormScreen(
          title: 'Add Topic',
          onSubmit: (name, description, modelUrl) {
            return _topicService.addTopic(
              name: name,
              description: description,
              modelUrl: modelUrl,
            );
          },
        ),
      ),
    );

    await _loadTopics();
  }

  Future<void> _openEditTopic(Topic topic) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TopicFormScreen(
          title: 'Edit Topic',
          initialTopic: topic,
          onSubmit: (name, description, modelUrl) {
            return _topicService.updateTopic(
              topic.copyWith(
                name: name,
                description: description,
                modelUrl: modelUrl,
              ),
            );
          },
        ),
      ),
    );

    await _loadTopics();
  }

  Future<void> _deleteTopic(Topic topic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Topic'),
        content: Text('Delete "${topic.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _topicService.deleteTopic(topic.id);
      await _loadTopics();
    }
  }

  Future<void> _seedExamples() async {
    await _topicService.seedExampleTopics();
    await _loadTopics();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Example topics added (if list was empty).')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredTopics = _filteredTopics;
    final subtitleStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: const Color(0xFF5A6F83),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('AR Learning Topics'),
        actions: [
          IconButton(
            onPressed: _loadTopics,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
          TextButton(
            onPressed: _seedExamples,
            child: const Text('Seed Examples'),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF2F7FB), Color(0xFFEAF3FA)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.cloud_off_rounded,
                                size: 36,
                                color: Color(0xFF5F7490),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Unable to load topics',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: subtitleStyle,
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: _loadTopics,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Try Again'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: const Color(0x141A9E8D),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.school_rounded),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${filteredTopics.length} Topic${filteredTopics.length == 1 ? '' : 's'} Visible',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Use search and subject filters, then open any topic in AR.',
                                        style: subtitleStyle,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Column(
                          children: [
                            TextField(
                              controller: _searchController,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Search topics',
                                hintText: 'Try heart, magnetic, molecule...',
                                prefixIcon: Icon(Icons.search_rounded),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 36,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _categories.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 6),
                                itemBuilder: (context, index) {
                                  final category = _categories[index];
                                  return ChoiceChip(
                                    selected: _selectedCategory == category,
                                    label: Text(category),
                                    onSelected: (_) {
                                      setState(() {
                                        _selectedCategory = category;
                                      });
                                    },
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _topics.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.auto_stories_outlined,
                                            size: 42,
                                            color: Color(0xFF5F7490),
                                          ),
                                          const SizedBox(height: 10),
                                          const Text(
                                            'No topics yet',
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Create your first topic or load examples to start quickly.',
                                            textAlign: TextAlign.center,
                                            style: subtitleStyle,
                                          ),
                                          const SizedBox(height: 12),
                                          ElevatedButton(
                                            onPressed: _seedExamples,
                                            child: const Text(
                                                'Load Example Topics'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : filteredTopics.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Card(
                                        child: Padding(
                                          padding: const EdgeInsets.all(20),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.filter_alt_off_rounded,
                                                size: 40,
                                                color: Color(0xFF5F7490),
                                              ),
                                              const SizedBox(height: 10),
                                              const Text(
                                                'No topics match this filter',
                                                style: TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                'Try a different keyword or switch category.',
                                                textAlign: TextAlign.center,
                                                style: subtitleStyle,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                            : RefreshIndicator(
                                onRefresh: _loadTopics,
                                child: ListView.separated(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 4, 16, 96),
                                  itemCount: filteredTopics.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    final topic = filteredTopics[index];
                                    return TopicCard(
                                      topic: topic,
                                      categoryLabel: _inferCategory(topic),
                                      onViewAr: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ARScanScreen(topic: topic),
                                          ),
                                        );
                                      },
                                      onEdit: () => _openEditTopic(topic),
                                      onDelete: () => _deleteTopic(topic),
                                    );
                                  },
                                ),
                              ),
                      ),
                    ],
                  ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddTopic,
        label: const Text('Add Topic'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}
