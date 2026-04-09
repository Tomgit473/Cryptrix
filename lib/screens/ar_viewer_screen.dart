import 'dart:io';

import 'package:ar_flutter_plugin_plus/ar_flutter_plugin_plus.dart';
import 'package:ar_flutter_plugin_plus/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin_plus/datatypes/hittest_result_types.dart';
import 'package:ar_flutter_plugin_plus/datatypes/node_types.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_location_manager.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_session_manager.dart';
import 'package:ar_flutter_plugin_plus/models/ar_anchor.dart';
import 'package:ar_flutter_plugin_plus/models/ar_hittest_result.dart';
import 'package:ar_flutter_plugin_plus/models/ar_node.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import '../models/topic.dart';
import '../services/supabase_topic_service.dart';

class ARViewerScreen extends StatefulWidget {
  const ARViewerScreen({super.key, required this.topic});

  final Topic topic;

  @override
  State<ARViewerScreen> createState() => _ARViewerScreenState();
}

class _ResolvedModel {
  const _ResolvedModel({
    required this.nodeType,
    required this.uri,
    required this.modeLabel,
  });

  final NodeType nodeType;
  final String uri;
  final String modeLabel;
}

class _HeartModelVariant {
  const _HeartModelVariant({required this.label, required this.modelRef});

  final String label;
  final String modelRef;
}

class _ARViewerScreenState extends State<ARViewerScreen> {
  ARSessionManager? _arSessionManager;
  ARObjectManager? _arObjectManager;
  ARAnchorManager? _arAnchorManager;

  ARNode? _placedNode;
  ARPlaneAnchor? _placedAnchor;
  _ResolvedModel? _resolvedModel;

  bool _initializing = true;
  bool _placing = false;
  bool _preparingModel = false;
  bool _allowTapReposition = true;
  bool _arEnabled = true;

  String _statusMessage = 'Initializing AR camera...';
  int _arViewVersion = 0;
  late String _activeModelUrl;

  double _scale = 0.06;
  double _sliderMaxScale = 12.0;

  static const List<_HeartModelVariant> _heartVariants =
      <_HeartModelVariant>[
    _HeartModelVariant(
      label: 'Normal Heart',
      modelRef: SupabaseTopicService.bundledHeartModelRef,
    ),
    _HeartModelVariant(
      label: 'Beating Heart',
      modelRef: SupabaseTopicService.bundledBeatingHeartModelRef,
    ),
  ];

  bool get _isHeartTopic {
    final topicLower = widget.topic.name.toLowerCase();
    return topicLower.contains('heart') ||
        widget.topic.modelUrl.trim() == SupabaseTopicService.bundledHeartModelRef ||
        widget.topic.modelUrl.trim() ==
            SupabaseTopicService.bundledBeatingHeartModelRef;
  }

  @override
  void initState() {
    super.initState();
    _activeModelUrl = widget.topic.modelUrl.trim();
    _scale = _recommendedScaleForTopic(widget.topic.name);
  }

  @override
  void dispose() {
    if (_placedNode != null) {
      _arObjectManager?.removeNode(_placedNode!);
    }
    if (_placedAnchor != null) {
      _arAnchorManager?.removeAnchor(_placedAnchor!);
    }
    _arSessionManager?.dispose();
    super.dispose();
  }

  Future<void> _onARViewCreated(
    ARSessionManager arSessionManager,
    ARObjectManager arObjectManager,
    ARAnchorManager arAnchorManager,
    ARLocationManager arLocationManager,
  ) async {
    _arSessionManager = arSessionManager;
    _arObjectManager = arObjectManager;
    _arAnchorManager = arAnchorManager;

    try {
      await _arSessionManager!.onInitialize(
        showFeaturePoints: false,
        showPlanes: true,
        showWorldOrigin: false,
        handleTaps: true,
        handlePans: true,
        handleRotation: true,
      );
      await _arObjectManager!.onInitialize(
        iosScaleFactor: 1.0,
        androidScaleFactor: 1.0,
      );

      _arSessionManager!.onPlaneOrPointTap = _onPlaneOrPointTapped;
      _arObjectManager!.onNodeTap = _onNodeTapped;
      _arObjectManager!.onPanStart = _onPanStarted;
      _arObjectManager!.onPanChange = _onPanChanged;
      _arObjectManager!.onPanEnd = _onPanEnded;
      _arObjectManager!.onRotationStart = _onRotationStarted;
      _arObjectManager!.onRotationChange = _onRotationChanged;
      _arObjectManager!.onRotationEnd = _onRotationEnded;

      if (!mounted) {
        return;
      }
      setState(() {
        _initializing = false;
        _statusMessage =
            'Move phone to detect floor/table, tap to place, drag to move, twist to rotate.';
      });

      await _prepareModelIfNeeded(showReadyMessage: false);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _initializing = false;
        _statusMessage = 'AR initialization failed: $error';
      });
    }
  }

  Future<void> _prepareModelIfNeeded({bool showReadyMessage = true}) async {
    if (_resolvedModel != null || _preparingModel) {
      return;
    }

    final modelUrl = _activeModelUrl.trim();
    if (modelUrl.isEmpty) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'No model URL configured for this topic.';
      });
      return;
    }

    if (SupabaseTopicService.isAssetModelRef(modelUrl)) {
      final assetPath = SupabaseTopicService.assetPathFromRef(modelUrl);
      final extension = SupabaseTopicService.modelExtensionFromUrl(modelUrl);
      if (assetPath == null || extension == null) {
        if (!mounted) {
          return;
        }
        setState(() {
          _statusMessage =
              'Invalid asset model reference. Use asset://filename.glb';
        });
        return;
      }

      _resolvedModel = _ResolvedModel(
        nodeType:
            extension == '.gltf' ? NodeType.localGLTF2 : NodeType.localGLB,
        uri: assetPath,
        modeLabel: 'Bundled asset',
      );
      if (showReadyMessage && mounted) {
        setState(() {
          _statusMessage =
              'Bundled model ready. Tap on a detected plane to place it.';
        });
      }
      return;
    }

    if (SupabaseTopicService.isDirectGlbUrl(modelUrl)) {
      _resolvedModel = _ResolvedModel(
        nodeType: NodeType.webGLB,
        uri: modelUrl,
        modeLabel: 'Web .glb',
      );
      if (showReadyMessage && mounted) {
        setState(() {
          _statusMessage = 'Model ready. Tap on a detected plane to place it.';
        });
      }
      return;
    }

    if (!SupabaseTopicService.isDirectGltfUrl(modelUrl)) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Unsupported model extension. Use .glb or .gltf URL.';
      });
      return;
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _preparingModel = true;
      _statusMessage = 'Preparing .gltf model for AR...';
    });

    try {
      final localFileName = await _downloadGltfToAppFolder(modelUrl);
      _resolvedModel = _ResolvedModel(
        nodeType: NodeType.fileSystemAppFolderGLTF2,
        uri: localFileName,
        modeLabel: 'Local .gltf',
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Model ready. Tap on a detected plane to place it.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Could not prepare .gltf model: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _preparingModel = false;
        });
      }
    }
  }

  Future<void> _switchHeartModel(String modelRef) async {
    if (_activeModelUrl.trim() == modelRef.trim()) {
      return;
    }

    final previousNode = _placedNode;
    final previousAnchor = _placedAnchor;

    if (previousNode != null) {
      await _arObjectManager?.removeNode(previousNode);
    }
    if (previousAnchor != null) {
      await _arAnchorManager?.removeAnchor(previousAnchor);
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _activeModelUrl = modelRef;
      _resolvedModel = null;
      _placedNode = null;
      _placedAnchor = null;
      _allowTapReposition = true;
      _scale = _recommendedScaleForTopic(widget.topic.name);
      _statusMessage =
          'Heart model switched. Tap on a detected plane to place it.';
    });

    await _prepareModelIfNeeded(showReadyMessage: false);
  }

  Future<String> _downloadGltfToAppFolder(String modelUrl) async {
    final response = await http.get(Uri.parse(modelUrl));
    if (response.statusCode >= 400) {
      throw Exception('HTTP ${response.statusCode} while downloading model.');
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final sourceName = Uri.parse(modelUrl).pathSegments.isEmpty
        ? 'model.gltf'
        : Uri.parse(modelUrl).pathSegments.last;
    final safeSourceName =
        sourceName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final fileName =
        '${widget.topic.id}_${DateTime.now().millisecondsSinceEpoch}_$safeSourceName';

    final file = File('${docsDir.path}/$fileName');
    await file.writeAsBytes(response.bodyBytes, flush: true);

    return fileName;
  }

  Future<void> _onPlaneOrPointTapped(
      List<ARHitTestResult> hitTestResults) async {
    if (!_arEnabled) {
      return;
    }

    if (_placing || _initializing || _preparingModel) {
      return;
    }

    if (!_allowTapReposition && _placedNode != null) {
      return;
    }

    final planeHitResults = hitTestResults
        .where((hit) => hit.type == ARHitTestResultType.plane)
        .toList();

    if (planeHitResults.isEmpty) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage =
            'No plane hit yet. Move device slowly to detect a floor/table.';
      });
      return;
    }

    await _prepareModelIfNeeded();
    if (_resolvedModel == null) {
      return;
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _placing = true;
      _statusMessage = 'Placing model...';
    });

    try {
      if (_placedNode != null) {
        await _arObjectManager?.removeNode(_placedNode!);
        _placedNode = null;
      }
      if (_placedAnchor != null) {
        await _arAnchorManager?.removeAnchor(_placedAnchor!);
        _placedAnchor = null;
      }

      final hit = planeHitResults.first;
      final anchor = ARPlaneAnchor(transformation: hit.worldTransform);
      final didAddAnchor = await _arAnchorManager?.addAnchor(anchor);

      if (didAddAnchor != true) {
        if (!mounted) {
          return;
        }
        setState(() {
          _statusMessage =
              'Could not create anchor on the selected plane. Try tapping again.';
        });
        return;
      }

      final node = ARNode(
        type: _resolvedModel!.nodeType,
        uri: _resolvedModel!.uri,
        transformation: _buildNodeTransform(),
      );

      final didAddNode =
          await _arObjectManager?.addNode(node, planeAnchor: anchor);
      if (didAddNode == true) {
        if (!mounted) {
          return;
        }
        setState(() {
          _placedAnchor = anchor;
          _placedNode = node;
          _allowTapReposition = false;
          _statusMessage =
              'Model placed (${_resolvedModel!.modeLabel}). Drag with one finger and twist with two fingers.';
        });
      } else {
        await _arAnchorManager?.removeAnchor(anchor);
        if (!mounted) {
          return;
        }
        setState(() {
          _statusMessage =
              'Model placement failed. Verify model URL points to a valid file.';
        });
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Placement error: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _placing = false;
        });
      }
    }
  }

  void _onNodeTapped(List<String> nodes) {
    if (!mounted || nodes.isEmpty) {
      return;
    }
    setState(() {
      _statusMessage =
          'Model selected. Drag to move and use two-finger twist to rotate.';
    });
  }

  void _onPanStarted(String nodeName) {
    if (!mounted) {
      return;
    }
    setState(() {
      _statusMessage = 'Moving model...';
    });
  }

  void _onPanChanged(String nodeName) {
    if (!mounted) {
      return;
    }
    setState(() {
      _statusMessage = 'Moving model...';
    });
  }

  void _onPanEnded(String nodeName, vm.Matrix4 newTransform) {
    _placedNode?.transform = newTransform;
    if (!mounted) {
      return;
    }
    setState(() {
      _scale = _extractUniformScale(newTransform);
      _statusMessage =
          'Model moved. Keep dragging or rotate for a better angle.';
    });
  }

  void _onRotationStarted(String nodeName) {
    if (!mounted) {
      return;
    }
    setState(() {
      _statusMessage = 'Rotating model...';
    });
  }

  void _onRotationChanged(String nodeName) {
    if (!mounted) {
      return;
    }
    setState(() {
      _statusMessage = 'Rotating model...';
    });
  }

  void _onRotationEnded(String nodeName, vm.Matrix4 newTransform) {
    _placedNode?.transform = newTransform;
    if (!mounted) {
      return;
    }
    setState(() {
      _scale = _extractUniformScale(newTransform);
      _statusMessage = 'Rotation updated.';
    });
  }

  double _extractUniformScale(vm.Matrix4 transform) {
    final translation = vm.Vector3.zero();
    final rotation = vm.Quaternion.identity();
    final scale = vm.Vector3.zero();
    transform.decompose(translation, rotation, scale);
    final avgScale = (scale.x.abs() + scale.y.abs() + scale.z.abs()) / 3.0;
    if (!avgScale.isFinite || avgScale <= 0) {
      return _scale;
    }
    return avgScale;
  }

  vm.Matrix4 _copyWithUniformScale(vm.Matrix4 source, double targetScale) {
    final translation = vm.Vector3.zero();
    final rotation = vm.Quaternion.identity();
    final currentScale = vm.Vector3.zero();
    source.decompose(translation, rotation, currentScale);
    return vm.Matrix4.compose(
      translation,
      rotation,
      vm.Vector3(targetScale, targetScale, targetScale),
    );
  }

  vm.Matrix4 _buildNodeTransform() {
    final transform = vm.Matrix4.identity();
    transform.scaleByVector3(vm.Vector3(_scale, _scale, _scale));
    return transform;
  }

  void _applyScale(double value) {
    final nextScale = value.clamp(0.02, _sliderMaxScale).toDouble();
    setState(() {
      _scale = nextScale;
      _statusMessage = 'Scale: ${nextScale.toStringAsFixed(3)}x';
    });
    if (_placedNode != null) {
      final currentTransform = _placedNode!.transform ?? vm.Matrix4.identity();
      _placedNode!.transform = _copyWithUniformScale(currentTransform, nextScale);
    }
  }

  Future<void> _resetPlacement() async {
    if (_placedNode != null) {
      await _arObjectManager?.removeNode(_placedNode!);
    }
    if (_placedAnchor != null) {
      await _arAnchorManager?.removeAnchor(_placedAnchor!);
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _placedNode = null;
      _placedAnchor = null;
      _allowTapReposition = true;
      _scale = _recommendedScaleForTopic(widget.topic.name);
      _statusMessage = 'AR reset complete. Tap a plane to place model again.';
    });
  }

  Future<void> _toggleARSession() async {
    if (_arEnabled) {
      await _resetPlacement();
      _arSessionManager?.dispose();
      if (!mounted) {
        return;
      }
      setState(() {
        _arEnabled = false;
        _initializing = false;
        _preparingModel = false;
        _placing = false;
        _resolvedModel = null;
        _arSessionManager = null;
        _arObjectManager = null;
        _arAnchorManager = null;
        _statusMessage = 'AR is OFF. Tap AR ON to re-enable camera.';
      });
      return;
    }

    setState(() {
      _arEnabled = true;
      _initializing = true;
      _placing = false;
      _preparingModel = false;
      _statusMessage = 'Turning AR ON...';
      _arViewVersion++;
    });
  }

  double _recommendedScaleForTopic(String topicName) {
    final name = topicName.toLowerCase();
    if (name.contains('heart') || name.contains('organ')) {
      return 0.18;
    }
    if (name.contains('magnetic') || name.contains('magnet')) {
      return 0.22;
    }
    if (name.contains('molecule') ||
        name.contains('h2o') ||
        name.contains('water')) {
      return 0.08;
    }
    return 0.1;
  }

  void _retryAR() {
    if (!_arEnabled) {
      return;
    }
    setState(() {
      _initializing = true;
      _placing = false;
      _statusMessage = 'Reinitializing AR camera...';
      _resolvedModel = null;
      _placedNode = null;
      _placedAnchor = null;
      _allowTapReposition = true;
      _arViewVersion++;
    });

    _arSessionManager?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final busy = _initializing || _placing || _preparingModel;

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.topic.name} - AR Camera'),
        actions: [
          IconButton(
            onPressed: _arEnabled ? _retryAR : null,
            icon: const Icon(Icons.refresh),
            tooltip: 'Retry AR Camera',
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD6DFE8)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _arEnabled
                      ? ARView(
                          key: ValueKey(_arViewVersion),
                          onARViewCreated: _onARViewCreated,
                          planeDetectionConfig:
                              PlaneDetectionConfig.horizontalAndVertical,
                        )
                      : Container(
                          color: const Color(0xFF0E1621),
                          alignment: Alignment.center,
                          child: const Text(
                            'AR is OFF\nTap AR ON to continue',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: const Color(0xD90F1B2A),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x336EDAD0)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: Color(0xFF9EE7DD),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMessage,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (busy)
              const Positioned(
                right: 16,
                top: 84,
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: const Color(0xE6101C2D),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0x4475E1D3)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AR Control Window',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _arEnabled ? _resetPlacement : null,
                            icon: const Icon(Icons.restart_alt),
                            label: const Text('Reset AR'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFE5FAF7),
                              side: const BorderSide(color: Color(0xFF43658D)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _toggleARSession,
                            icon: Icon(
                              _arEnabled ? Icons.toggle_on : Icons.toggle_off,
                            ),
                            label: Text(_arEnabled ? 'AR ON' : 'AR OFF'),
                            style: FilledButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: _arEnabled
                                  ? const Color(0xFF2E8E84)
                                  : const Color(0xFF5A6475),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_isHeartTopic) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Heart Variant',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _heartVariants.map((variant) {
                          final selected = _activeModelUrl == variant.modelRef;
                          return ChoiceChip(
                            label: Text(variant.label),
                            selected: selected,
                            showCheckmark: false,
                            selectedColor: const Color(0xFF5FD3BC),
                            backgroundColor: const Color(0xFF2A3A54),
                            labelStyle: TextStyle(
                              color: selected ? const Color(0xFF0E1A2A) : Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) => _switchHeartModel(variant.modelRef),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.zoom_in,
                            color: Colors.white70, size: 17),
                        const SizedBox(width: 6),
                        const Text(
                          'Zoom',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${_scale.toStringAsFixed(3)}x',
                          style: const TextStyle(
                            color: Color(0xFFA5EDE2),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: const Color(0xFF5FD3BC),
                        inactiveTrackColor: const Color(0xFF2A3A54),
                        thumbColor: Colors.white,
                        overlayColor: const Color(0x335FD3BC),
                      ),
                      child: Slider(
                        min: 0.02,
                        max: _sliderMaxScale,
                        value: _scale.clamp(0.02, _sliderMaxScale),
                        divisions: 140,
                        onChanged:
                            (!_arEnabled || _placedNode == null) ? null : _applyScale,
                      ),
                    ),
                    Text(
                      (!_arEnabled)
                          ? 'AR is off. Turn it on to place and interact with model.'
                          : _resolvedModel == null
                              ? 'Place model, then drag with one finger and twist with two fingers.'
                          : _isHeartTopic
                              ? 'Switch heart variant above. Move with one finger, rotate with two-finger twist.'
                              : 'Move with one finger, rotate with two-finger twist. Zoom with bar.',
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
