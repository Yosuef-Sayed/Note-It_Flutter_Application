import 'package:flutter/foundation.dart';

@immutable
class Deck {
  const Deck({
    required this.id,
    required this.name,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
    this.description = '',
    this.icon = 'style',
    this.folderId,
    this.tagIds = const [],
    this.isArchived = false,
    this.sortOrder = 0,
    this.newPerDay = 20,
  });

  final String id;
  final String name;
  final String description;
  final int color;
  final String icon;
  final String? folderId;
  final List<String> tagIds;
  final bool isArchived;
  final int sortOrder;
  final int newPerDay;
  final DateTime createdAt;
  final DateTime updatedAt;

  Deck copyWith({
    String? name,
    String? description,
    int? color,
    String? folderId,
    bool clearFolder = false,
    List<String>? tagIds,
    bool? isArchived,
    int? sortOrder,
    int? newPerDay,
  }) => Deck(
    id: id,
    name: name ?? this.name,
    description: description ?? this.description,
    color: color ?? this.color,
    icon: icon,
    folderId: clearFolder ? null : (folderId ?? this.folderId),
    tagIds: tagIds ?? this.tagIds,
    isArchived: isArchived ?? this.isArchived,
    sortOrder: sortOrder ?? this.sortOrder,
    newPerDay: newPerDay ?? this.newPerDay,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

enum CardMaturity { newCard, learning, young, mature }

@immutable
class Flashcard {
  const Flashcard({
    required this.id,
    required this.deckId,
    required this.front,
    required this.back,
    required this.due,
    required this.createdAt,
    required this.updatedAt,
    this.tagIds = const [],
    this.sortOrder = 0,
    this.isSuspended = false,
    this.fsrsState = 1,
    this.step,
    this.stability,
    this.difficulty,
    this.lastReview,
    this.reps = 0,
    this.lapses = 0,
    this.correct = 0,
    this.incorrect = 0,
  });

  final String id;
  final String deckId;

  /// Front / back text with light formatting (**bold**, *italic*, `code`,
  /// "- " bullets).
  final String front;
  final String back;
  final List<String> tagIds;
  final int sortOrder;
  final bool isSuspended;

  // FSRS state
  final int fsrsState; // 1 learning, 2 review, 3 relearning
  final int? step;
  final double? stability;
  final double? difficulty;
  final DateTime due;
  final DateTime? lastReview;
  final int reps;
  final int lapses;

  // Self-graded accuracy (review + practice).
  final int correct;
  final int incorrect;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isNew => lastReview == null;

  /// Days between the last review and the due date (the current interval).
  int get intervalDays => lastReview == null ? 0 : due.difference(lastReview!).inDays;

  CardMaturity get maturity {
    if (isNew) return CardMaturity.newCard;
    if (fsrsState != 2) return CardMaturity.learning;
    return intervalDays >= 21 ? CardMaturity.mature : CardMaturity.young;
  }

  bool isDue(DateTime nowUtc) => !isSuspended && !isNew && !due.isAfter(nowUtc);

  double get accuracy => correct + incorrect == 0 ? 0 : correct / (correct + incorrect);
}

@immutable
class DeckSummary {
  const DeckSummary({
    required this.deck,
    required this.total,
    required this.newCount,
    required this.dueCount,
    required this.learningCount,
    required this.matureCount,
  });
  final Deck deck;
  final int total;
  final int newCount;
  final int dueCount;
  final int learningCount;
  final int matureCount;

  double get masteredShare => total == 0 ? 0 : matureCount / total;
}
