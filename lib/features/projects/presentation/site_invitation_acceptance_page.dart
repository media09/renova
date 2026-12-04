import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/feedback/renova_feedback.dart';

class SiteInvitationAcceptancePage extends StatefulWidget {
  const SiteInvitationAcceptancePage({super.key,required this.client,required this.token});
  final SupabaseClient client;
  final String token;
  @override
  State<SiteInvitationAcceptancePage> createState()=>_SiteInvitationAcceptancePageState();
}

class _SiteInvitationAcceptancePageState extends State<SiteInvitationAcceptancePage> {
  bool _accepting=false;
  bool _loading=true;
  Map<String,dynamic>? _invitation;
  String? _error;

  @override void initState(){super.initState();_loadPreview();}

  Future<void> _loadPreview() async {
    try{
      final response=await widget.client.functions.invoke('preview-site-invitation',body:{'code':widget.token});
      if(response.data is! Map)throw const FormatException('Détails d’invitation indisponibles.');
      if(mounted)setState(()=>_invitation=Map<String,dynamic>.from(response.data as Map));
    }on FunctionException catch(error){
      final details=error.details;
      if(mounted)setState(()=>_error=details is Map?(details['error']?.toString()??'Invitation invalide ou expirée.'):'Invitation invalide ou expirée.');
    }catch(_){if(mounted)setState(()=>_error='Impossible de vérifier cette invitation. Vérifiez votre connexion.');}
    finally{if(mounted)setState(()=>_loading=false);}
  }

  Future<void> _accept() async {
    final invitation=_invitation;if(invitation==null)return;
    setState(()=>_accepting=true);
    try{
      await widget.client.functions.invoke('accept-site-invitation',body:{'code':widget.token});
      if(!mounted)return;
      RenovaFeedback.show(context,message:'Vous avez maintenant accès au chantier invité.',kind:FeedbackKind.success);
      Navigator.of(context).pop(true);
    }on FunctionException catch(error){
      if(mounted){
        final details=error.details;
        RenovaFeedback.show(context,message:details is Map?(details['error']?.toString()??'L’invitation n’a pas pu être acceptée.'):'L’invitation n’a pas pu être acceptée.',kind:FeedbackKind.error);
      }
    }catch(_){
      if(mounted)RenovaFeedback.show(context,message:'Vérifiez votre connexion puis réessayez.',kind:FeedbackKind.error);
    }finally{if(mounted)setState(()=>_accepting=false);}
  }

  Future<void> _decline() async {
    final id=_invitation?['invitationId']?.toString();if(id==null)return;
    setState(()=>_accepting=true);
    try{
      await widget.client.rpc('decline_site_invitation',params:{'p_invitation_id':id});
      if(!mounted)return;
      RenovaFeedback.show(context,message:'Invitation refusée.',kind:FeedbackKind.success);
      Navigator.of(context).pop(false);
    }catch(_){
      if(mounted)RenovaFeedback.show(context,message:'L’invitation n’a pas pu être refusée.',kind:FeedbackKind.error);
    }finally{if(mounted)setState(()=>_accepting=false);}
  }

  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Invitation au chantier')),
    body:Center(child:Padding(padding:const EdgeInsets.all(24),child:ConstrainedBox(
      constraints:const BoxConstraints(maxWidth:480),
      child:Card(child:Padding(padding:const EdgeInsets.all(24),child:_loading
        ?const Center(child:CircularProgressIndicator())
        :_error!=null
          ?Column(mainAxisSize:MainAxisSize.min,children:[
            const Icon(Icons.error_outline,size:48),const SizedBox(height:14),
            Text(_error!,textAlign:TextAlign.center),
          ])
          :_invitation==null
            ?const Text('Invitation indisponible.')
            :Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
              Icon(Icons.apartment_rounded,size:48,color:Theme.of(context).colorScheme.primary),
              const SizedBox(height:16),
              Text(_invitation!['siteName']?.toString()??'Chantier RENOVA',
                style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
              const SizedBox(height:8),
              Text('Invité par : ${_invitation!['inviterName']??'Responsable du chantier'}'),
              if((_invitation!['siteCity']??'').toString().isNotEmpty)Text('Ville : ${_invitation!['siteCity']}'),
              if((_invitation!['siteAddress']??'').toString().isNotEmpty)Text('Adresse : ${_invitation!['siteAddress']}'),
              Text('Statut : ${_siteStatus(_invitation!['siteStatus']?.toString()??'')}'),
              Text('Rôle : ${_role(_invitation!['role']?.toString()??'')}'),
              Text('E-mail du compte : ${widget.client.auth.currentUser?.email??'Non disponible'}'),
              const Divider(height:24),
              Text('Finances : ${_invitation!['canViewFinances']==true?'Consultation autorisée':'Non autorisé'}'),
              Text('Documents : ${_invitation!['canViewDocuments']==true?'Consultation autorisée':'Non autorisé'}'),
              Text('Observations : ${_invitation!['canPostObservations']==true?'Publication autorisée':'Non autorisé'}'),
              Text('Expiration : ${_date(_invitation!['expiresAt']?.toString())}'),
              const SizedBox(height:20),
              SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_accepting?null:_accept,
                icon:_accepting?const SizedBox.square(dimension:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.check),
                label:Text(_accepting?'Traitement…':'Accepter l’invitation'))),
              SizedBox(width:double.infinity,child:TextButton(
                onPressed:_accepting?null:_decline,child:const Text('Refuser l’invitation'))),
            ]),
      ))),
    )),
  );
}

String _date(String? value){final d=DateTime.tryParse(value??'')?.toLocal();if(d==null)return '—';return d.day.toString().padLeft(2,'0')+'/'+d.month.toString().padLeft(2,'0')+'/'+d.year.toString();}
String _siteStatus(String value)=>switch(value){'planned'=>'Planifié','active'=>'En cours','paused'=>'En pause','completed'=>'Terminé','archived'=>'Archivé',_=>'Inconnu'};
String _role(String value)=>switch(value){'engineer'=>'Ingénieur','architect'=>'Architecte','project_manager'=>'Chef de projet','site_supervisor'=>'Chef de chantier','mason'=>'Maçon','artisan'=>'Artisan','contractor'=>'Entrepreneur','technician'=>'Technicien','supplier'=>'Fournisseur','owner'=>'Propriétaire','client'=>'Client','laborer'=>'Manœuvre',_=>'Membre'};
