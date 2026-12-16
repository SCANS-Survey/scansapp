import 'package:flutter_test/flutter_test.dart';
import 'package:scansapp/game_controller.dart';

void main() {
  test('emits one press until the button is released', () async {
    final pressedButtons = <String>[];
    final monitor = GameControllerMonitor(callback: pressedButtons.add);

    monitor.receiveMessage('L1');
    monitor.receiveMessage('L1');
    monitor.releaseButton('L1');
    monitor.receiveMessage('L1');

    expect(pressedButtons, ['L1', 'L1']);

    monitor.dispose();
  });

  test('tracks held buttons independently', () async {
    final pressedButtons = <String>[];
    final monitor = GameControllerMonitor(callback: pressedButtons.add);

    monitor.receiveMessage('L1');
    monitor.receiveMessage('R1');
    monitor.releaseButton('L1');
    monitor.receiveMessage('L1');
    monitor.receiveMessage('R1');

    expect(pressedButtons, ['L1', 'R1', 'L1']);

    monitor.dispose();
  });
}
