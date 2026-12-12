import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/data/agent_task.dart';

void main() {
  test('a stopped task survives a round trip through json', () {
    final AgentTask task = AgentTask(
      conversationId: 'conv-1',
      site: 'aistudio.google.com',
      steps: 7,
      at: DateTime(2026, 12, 13, 1, 20),
    );
    final AgentTask? back = AgentTask.fromJson(task.toJson());
    expect(back, isNotNull);
    expect(back!.conversationId, 'conv-1');
    expect(back.site, 'aistudio.google.com');
    expect(back.steps, 7);
    expect(back.at, DateTime(2026, 12, 13, 1, 20));
  });

  test('a record with no conversation is not a task', () {
    expect(AgentTask.fromJson(<String, dynamic>{'site': 'x'}), isNull);
  });
}
