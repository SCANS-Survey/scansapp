import 'package:heading_sensor/heading_sensor.dart';

/**
 * Read phones heading sensor and provide heading information.
 * 
 */
class HeadingService {
  // start a time to read heading once a second and provide heading information to the callback function.

}

int lastSent = 0;

Future<void> startHeadingService(Function(double heading) callback) async {
  // Start listening to heading sensor
  if ((!await HeadingSensor.isAvailable())) {
    print('Heading sensor is not available on this device.');
    return;
  }
  final subscription = HeadingSensor.events(rate: SensorRate.ui).listen((HeadingEvent event) {
    //callback(event.heading);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - lastSent >= 1000) { // Send heading every second
      lastSent = now;
      callback(event.heading);
      print('Heading: ${event}');
    } 
  });
}