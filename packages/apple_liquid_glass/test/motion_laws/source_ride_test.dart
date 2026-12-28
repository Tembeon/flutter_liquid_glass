import 'package:apple_liquid_glass/src/motion_laws/source_ride.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SourceRide ride() => SourceRide()
    ..goesAlong(0, shows: true, look: 'photo')
    ..setOff(1)
    ..advanced(1.01)
    ..goesAlong(1.01, shows: true, look: 'photo');

  test('a zoom flies to where its source is laid out in the frame it sets off '
      'in, and goes along with it from the next one on', () {
    final ride = SourceRide()..goesAlong(0, shows: true, look: 'photo');
    expect(ride.goesAlong(1, shows: true, look: 'photo'), isFalse);
    ride.setOff(1);
    expect(ride.goesAlong(1, shows: true, look: 'photo'), isFalse);
    ride.advanced(1.01);
    expect(ride.goesAlong(1.01, shows: true, look: 'photo'), isFalse);
    ride.advanced(1.02);
    expect(ride.goesAlong(1.02, shows: true, look: 'photo'), isTrue);
    ride.setOff(2);
    expect(ride.goesAlong(2, shows: true, look: 'photo'), isFalse);
  });

  test('a zoom flies to what another thing shows from then on', () {
    final zoom = ride();
    expect(zoom.goesAlong(1.1, shows: true, look: 'other'), isFalse);
    expect(zoom.goesAlong(1.2, shows: true, look: 'other'), isTrue);
  });

  test('a zoom flies to where its source shows again after nothing did', () {
    final zoom = ride();
    expect(zoom.goesAlong(1.1, shows: false, look: 'photo'), isFalse);
    expect(zoom.goesAlong(1.2, shows: true, look: 'photo'), isFalse);
    expect(zoom.goesAlong(1.3, shows: true, look: 'photo'), isTrue);
  });
}
