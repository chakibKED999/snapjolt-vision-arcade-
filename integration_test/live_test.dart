// Run only with tool/local.py --browser-test. The browser then has a fixture camera.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:snapjolt/core/domain.dart';
import 'package:snapjolt/core/network.dart';
import 'package:snapjolt/core/preferences.dart';
import 'package:snapjolt/core/session.dart';
import 'package:snapjolt/main.dart';
import 'package:snapjolt/play/lens.dart';
import 'package:uuid/uuid.dart';

void main(){
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Browser → Firebase → camera → model → score → history → deletion',(tester)async{
    const local=bool.fromEnvironment('SNAPJOLT_LAB');
    if(!kIsWeb||!local||!const bool.fromEnvironment('TEST_CAMERA')){
      fail('Launch with python tool/local.py --browser-test, which supplies the test camera.');
    }
    final api=await CloudArcade.connect().timeout(const Duration(seconds:40));
    expect(api.local,isTrue);
    const id=Uuid();
    final name='j${id.v4().split('-').first}@example.test';
    final password=id.v4();
    final prefs=Preferences(persistent:false)..reduceMotion=true;
    final s=Session(api,prefs);
    await s.create(name,password,'Zina','Martin',Game.echo);
    expect(s.player!.points,0);
    expect(s.games!.limits.length,3);
    await s.exit();
    await s.signIn(name,password);
    expect(s.player!.first,'Zina');
    await tester.pumpWidget(SnapJolt(session:s));
    await tester.pump(const Duration(milliseconds:300));
    expect(find.text('Zina Martin'),findsOneWidget);
    final match=await api.start(Game.duel,Room.desk);
    final camera=CameraLens(front:true);
    late String jpeg;
    try{
      await camera.start();
      expect(camera.status,CameraStatus.live);
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:camera.view())));
      await tester.pump(const Duration(milliseconds:500));
      jpeg=await camera.capture();
      expect(jpeg.length,greaterThan(4000));
    }finally{
      await camera.stop();
      camera.dispose();
    }
    final turn=await api.submit(match,id.v4(),jpeg,null);
    expect(turn.attempts,1);
    expect(turn.last?.label,'rock');
    expect(turn.turn,1);
    final done=await api.finish(match.id);
    expect(done?.early,isTrue);
    await s.refresh();
    expect(s.player!.points,done!.score);
    expect(s.player!.played,1);
    final entries=await api.history(20).firstWhere((r)=>r.isNotEmpty).timeout(const Duration(seconds:10));
    expect(entries.single.id,match.id);
    final ranks=await api.standings().firstWhere((r)=>r.isNotEmpty).timeout(const Duration(seconds:10));
    expect(ranks.single.points,done.score);
    await s.exit(deleteWithPassword:password);
    expect(api.uid,isNull);
    s.dispose();
  },timeout:const Timeout(Duration(minutes:3)));
}
