import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/sponsor.dart';
import 'strings.dart';

class SponsorCard extends StatelessWidget {
  const SponsorCard({super.key,required this.t,required this.enabled,required this.dismiss});
  final Words t;
  final bool enabled;
  final Future<void> Function() dismiss;
  @override
  Widget build(BuildContext context){
    final creative=enabled?SponsorCreative.fromBuild():null;
    if(creative==null)return const SizedBox.shrink();
    return Padding(padding:const EdgeInsets.only(top:28),child:Card(
      child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(t('sponsored'),style:Theme.of(context).textTheme.labelMedium)),
          IconButton(onPressed:dismiss,icon:const Icon(Icons.close),tooltip:t('hideSponsors'))]),
        Text(creative.name,style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:6),Text(creative.message),
        if(creative.destination!=null)TextButton(onPressed:()async{
          final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
            title:Text(t('sponsorExternal')),content:Text('${t('sponsorExternalInfo')}\n\n${creative.destination!.host}'),
            actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('cancel'))),
              FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('proceed')))]));
          if(confirmed!=true||!context.mounted)return;
          try{
            if(!await launchUrl(creative.destination!,mode:LaunchMode.externalApplication)&&context.mounted){
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('error'))));
            }
          }catch(_){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('error'))));}
        },child:Text(t('sponsorVisit'))),
      ])),
    ));
  }
}
