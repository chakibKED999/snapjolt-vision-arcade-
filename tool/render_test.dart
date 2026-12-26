// Render actual Flutter widgets using sample player records from the test package.
// Run with: flutter test tool/render_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapjolt/core/domain.dart';
import 'package:snapjolt/play/intro.dart';
import 'package:snapjolt/play/play_page.dart';
import 'package:snapjolt/play/results.dart';
import 'package:snapjolt/ui/profile.dart';
import 'package:snapjolt/ui/records.dart';

import '../test/support/harness.dart';
import '../test/support/lab.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  testWidgets('Render the arcade at phone dimensions',(t)async{
    const dense=bool.fromEnvironment('STORE');
    const w=dense?405.0:390.0,h=dense?824.0:844.0;
    sizeAt(t,const Size(w,h));
    final output=Directory(dense?'docs/screens':'./.local/screens')..createSync(recursive:true);
    final s=await example();
    final login=await example(authenticated:false);
    final french=await example(french:true);
    final fresh=await example(service:LabService(fresh:true));
    const boundary=ValueKey('capture');
    Future<void> capture(String name)async{
      await t.pumpAndSettle();
      for(int i=0;i<3;i++){
        await t.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:100)));
        await t.pump(const Duration(milliseconds:110));
      }
      final render=t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
      await t.runAsync(()async{
        final image=await render.toImage(pixelRatio:dense?8/3:1.25);
        final png=await image.toByteData(format:ui.ImageByteFormat.png);
        File('${output.path}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
        image.dispose();
      });
      expect(t.takeException(),isNull,reason:name);
    }

    Future<void> screen(String name,Widget page)async{
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(renderApp(s,page,key:boundary));
      await capture(name);
    }
    await t.pumpWidget(renderApp(login,null,key:boundary));
    await capture('login');
    await tap(t,key('auth.switch'));
    await capture('signup');
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(renderApp(s,null,key:boundary));
    for(final (i,title) in ['home','games','standings','profile'].indexed){
      s.go(i);
      await capture(title);
    }
    await screen('history',const HistoryPage());
    await screen('settings',const SettingsPage());
    await screen('instructions',const GameIntro(Game.duel));
    await screen('echo',PlayPage(initial:Run(gameJson(Game.echo)),lens:TestLens()));
    await screen('bingo',PlayPage(initial:Run({...gameJson(Game.bingo),'marked':[0,4],
      'score':100,'hits':2,'attempts':2}),lens:TestLens()));
    if(!dense){
      final file=File('.local/samples/fist.jpg');
      if(file.existsSync()){
        await screen('camera',PlayPage(initial:Run(gameJson(Game.duel)),
          lens:TestLens(testJpeg:base64Encode(file.readAsBytesSync()))));
      }
    }
    await screen('duel',Scaffold(body:TurnCard(Run({...gameJson(Game.duel),
      'turn':2,'attempts':2,'hits':2,'score':120,
      'throws':[{'you':'scissors','bot':'paper','outcome':'win'},{'you':'paper','bot':'rock','outcome':'win'}],
      'last':{'label':'paper','bot':'rock',
      'outcome':'win','confidence':.929,'delta':60}}),next:(){},exit:(){})));
    await screen('results',Scaffold(body:Results(RoundResult(demoResult),replay:(){},close:(){},busy:false)));
    if(!dense){
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(renderApp(french,null,key:boundary));
      await capture('french');
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(renderApp(fresh,null,key:boundary));
      await capture('empty');
    }
    await t.pumpWidget(const SizedBox.shrink());
    for(final player in [s,login,french,fresh]) {player.dispose();}
  });
}
