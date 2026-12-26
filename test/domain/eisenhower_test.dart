import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/entities/local_date.dart';
import 'package:note_it/domain/services/task_planner.dart';

TaskItem task({TaskPriority p = TaskPriority.none, LocalDate? due, Urgency u = Urgency.auto}) => TaskItem(
  id: 'x',
  title: 't',
  priority: p,
  dueDate: due,
  urgency: u,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  final today = LocalDate(2026, 12, 23);
  test('importance comes from priority', () {
    expect(Eisenhower.of(task(p: TaskPriority.high), today), Quadrant.schedule);
    expect(Eisenhower.of(task(p: TaskPriority.medium), today), Quadrant.schedule);
    expect(Eisenhower.of(task(p: TaskPriority.low), today), Quadrant.later);
  });
  test('automatic urgency: due within 2 days or overdue', () {
    expect(Eisenhower.of(task(p: TaskPriority.high, due: today.addDays(2)), today), Quadrant.doFirst);
    expect(Eisenhower.of(task(p: TaskPriority.high, due: today.addDays(3)), today), Quadrant.schedule);
    expect(Eisenhower.of(task(due: today.addDays(-5)), today), Quadrant.delegate);
  });
  test('explicit urgency overrides the date', () {
    expect(Eisenhower.of(task(due: today, u: Urgency.notUrgent), today), Quadrant.later);
    expect(Eisenhower.of(task(u: Urgency.urgent), today), Quadrant.delegate);
  });
  test('moveTo lands in the target quadrant with minimal change', () {
    for (final q in Quadrant.values) {
      for (final start in [task(), task(p: TaskPriority.high, due: today)]) {
        expect(Eisenhower.of(Eisenhower.moveTo(start, q), today), q);
      }
    }
    // Already-important medium stays medium when moving between important quadrants.
    expect(Eisenhower.moveTo(task(p: TaskPriority.medium), Quadrant.doFirst).priority, TaskPriority.medium);
  });
}
