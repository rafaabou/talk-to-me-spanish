import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../models/grammar_lab.dart';
import '../models/speech_drills.dart';

class SpeechDrillRepository {
  static final SpeechDrillRepository instance = SpeechDrillRepository._();
  SpeechDrillRepository._();

  static const String assetPath = 'assets/speech/reductions.json';
  static const String fillersAssetPath = 'assets/speech/fillers.json';
  static const String falseFriendsAssetPath =
      'assets/speech/false_friends.json';
  ReductionKit? _cache;
  FillerKit? _fillers;
  FalseFriendKit? _falseFriends;

  Future<ReductionKit> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    String raw;
    try {
      raw = await rootBundle.loadString(assetPath);
    } catch (_) {
      raw = await File(assetPath).readAsString();
    }
    final kit = ReductionKit.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _cache = kit;
    return kit;
  }

  Future<FillerKit> loadFillers() async {
    final cached = _fillers;
    if (cached != null) return cached;
    String raw;
    try {
      raw = await rootBundle.loadString(fillersAssetPath);
    } catch (_) {
      raw = await File(fillersAssetPath).readAsString();
    }
    final kit = FillerKit.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _fillers = kit;
    return kit;
  }

  Future<FalseFriendKit> loadFalseFriends() async {
    final cached = _falseFriends;
    if (cached != null) return cached;
    String raw;
    try {
      raw = await rootBundle.loadString(falseFriendsAssetPath);
    } catch (_) {
      raw = await File(falseFriendsAssetPath).readAsString();
    }
    final kit = FalseFriendKit.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    _falseFriends = kit;
    return kit;
  }
}
