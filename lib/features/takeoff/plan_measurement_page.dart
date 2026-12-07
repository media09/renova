import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PlanMeasurementPage extends StatefulWidget {
  const PlanMeasurementPage({super.key,required this.client,required this.organizationId,required this.sessionId,required this.document});
  final SupabaseClient client;
  final String organizationId,sessionId;
  final Map<String,dynamic> document;
  @override State<PlanMeasurementPage> createState()=>_PlanMeasurementPageState();
}
enum _PlanTool { calibrate, length, area, count }

class _PlanMeasurementPageState extends State<PlanMeasurementPage> {
  static const double _canvasWidth=720;
  PdfDocument? _document;
  Uint8List? _pageBytes;
  double _pageHeight=900;
  int _pageNumber=1,_pageCount=1;
  bool _loading=true,_saving=false;
  String? _error;
  _PlanTool _tool=_PlanTool.calibrate;
  final List<Offset> _points=[];
  double? _scaleMeters,_scalePixels;

  @override void initState(){super.initState();_openDocument();}
  @override void dispose(){final d=_document;if(d!=null)d.close();super.dispose();}

  Future<void> _openDocument() async {
    setState(()=>_loading=true);
    try{
      final siteId=widget.document['site_id'] as String?;
      final bucket=siteId==null?'renova-org-documents':'renova-site-documents';
      final bytes=await widget.client.storage.from(bucket).download(widget.document['storage_path'].toString());
      final doc=await PdfDocument.openData(bytes);
      _document=doc;_pageCount=doc.pagesCount;
      await _renderPage(1);
    }catch(_){if(mounted)setState(() { _error='Ce plan PDF n’a pas pu être rendu sur cet appareil. Vérifiez le fichier et vos droits de lecture.'; _loading=false; });}
  }
  Future<void> _renderPage(int number) async {
    final doc=_document;if(doc==null)return;
    setState(()=>_loading=true);
    try{
      final page=await doc.getPage(number);
      final w=page.width,h=page.height;
      final rendered=await page.render(width:w*1.8,height:h*1.8,format:PdfPageImageFormat.png);
      await page.close();
      if(!mounted)return;
      setState(() { _pageNumber=number; _pageHeight=_canvasWidth*h/w; _pageBytes=rendered?.bytes; _loading=false; _points.clear(); });
    }catch(_){if(mounted)setState(() { _error='La page PDF demandée ne peut pas être affichée.'; _loading=false; });}
  }
  double _distance(Offset a,Offset b){
    final dx=(a.dx-b.dx)*_canvasWidth,dy=(a.dy-b.dy)*_pageHeight;
    return sqrt(dx*dx+dy*dy);
  }
  void _tap(Offset pos){
    if(_loading||_saving)return;
    final p=Offset((pos.dx/_canvasWidth).clamp(0.0,1.0).toDouble(),(pos.dy/_pageHeight).clamp(0.0,1.0).toDouble());
    setState(()=>_points.add(p));
    if(_tool==_PlanTool.calibrate&&_points.length==2)_calibrate();
    if(_tool==_PlanTool.length&&_points.length==2)_saveLine();
  }
  Future<void> _calibrate() async {
    final c=TextEditingController();
    final meters=await showDialog<double>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Calibrer l’échelle du plan'),
      content:TextField(controller:c,autofocus:true,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Distance réelle entre les deux points',suffixText:'m',hintText:'Ex. 4,50')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:(){final v=double.tryParse(c.text.trim().replaceAll(',','.'));if(v!=null&&v>0)Navigator.pop(ctx,v);},child:const Text('Valider'))],
    ));
    c.dispose();
    if(meters==null||!mounted||_points.length!=2){if(mounted)setState(()=>_points.clear());return;}
    final pixels=_distance(_points[0],_points[1]);
    if(pixels<=0){setState(()=>_points.clear());return;}
    setState(() { _scaleMeters=meters; _scalePixels=pixels; _points.clear(); });
    await _saveMeasurement(label:'Calibration d’échelle',type:'custom',value:meters,unit:'m',points:const[],createItem:false);
  }
  Future<void> _saveLine() async {
    if(_scaleMeters==null||_scalePixels==null){_message('Calibrez d’abord l’échelle du plan.');setState(()=>_points.clear());return;}
    final value=_distance(_points[0],_points[1])*_scaleMeters!/_scalePixels!;
    await _askLabelAndSave(type:'length',value:value,unit:'m',hint:'Longueur mesurée');
  }
  double _polygonArea(List<Offset> pts){
    var sum=0.0;
    for(var i=0;i<pts.length;i++){
      final a=pts[i],b=pts[(i+1)%pts.length];
      sum+=(a.dx*_canvasWidth)*(b.dy*_pageHeight)-(b.dx*_canvasWidth)*(a.dy*_pageHeight);
    }
    return sum.abs()/2;
  }
  Future<void> _finishArea() async {
    if(_points.length<3){_message('Placez au moins trois points pour fermer une surface.');return;}
    if(_scaleMeters==null||_scalePixels==null){_message('Calibrez d’abord l’échelle du plan.');return;}
    final ratio=_scaleMeters!/_scalePixels!;
    await _askLabelAndSave(type:'area',value:_polygonArea(_points)*ratio*ratio,unit:'m²',hint:'Surface mesurée');
  }
  Future<void> _finishCount() async {
    if(_points.isEmpty){_message('Touchez chaque symbole à compter sur le plan.');return;}
    await _askLabelAndSave(type:'count',value:_points.length.toDouble(),unit:'unité',hint:'Éléments comptés');
  }
  Future<void> _askLabelAndSave({required String type,required double value,required String unit,required String hint}) async {
    final c=TextEditingController(text:hint);
    final label=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Enregistrer la mesure'),
      content:TextField(controller:c,autofocus:true,decoration:const InputDecoration(labelText:'Désignation')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text.trim()),child:const Text('Enregistrer'))],
    ));
    c.dispose();
    if(label==null||label.length<2){if(mounted)setState(()=>_points.clear());return;}
    await _saveMeasurement(label:label,type:type,value:value,unit:unit,points:List<Offset>.from(_points),createItem:true);
  }
  Future<void> _saveMeasurement({required String label,required String type,required double value,required String unit,required List<Offset> points,required bool createItem}) async {
    setState(()=>_saving=true);
    String? itemId;
    try{
      if(createItem){
        final item=await widget.client.from('takeoff_items').insert({
          'session_id':widget.sessionId,'organization_id':widget.organizationId,'category':'custom',
          'description':label,'unit':unit,'quantity':value,
          'formula':'Mesure assistée sur plan PDF · page $_pageNumber',
          'assumptions':'Mesure manuelle tracée sur le plan. Vérifier les cotes et l’échelle avant validation.',
          'parameters':{'page_number':_pageNumber,'tool':type,'scale_meters':_scaleMeters,'scale_pixels':_scalePixels},
          'position':DateTime.now().millisecondsSinceEpoch,
        }).select('id').single();
        itemId=item['id'].toString();
      }
      await widget.client.from('takeoff_measurements').insert({
        'session_id':widget.sessionId,'item_id':itemId,'organization_id':widget.organizationId,
        'sheet_label':widget.document['title'].toString(),'page_number':_pageNumber,
        'measurement_type':type,'label':label,'raw_value':value,'unit':unit,
        'scale_reference_length_m':_scaleMeters,'scale_reference_pixels':_scalePixels,
        'source':'plan_assisted',
        'geometry':{'tool':type,'points':points.map((p)=>{'x':p.dx,'y':p.dy}).toList()},
        'notes':'Relevé réalisé sur le plan PDF importé.','created_by':widget.client.auth.currentUser!.id,
      });
      await widget.client.from('takeoff_sessions').update({'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',widget.sessionId);
      if(!mounted)return;
      setState(() { _points.clear(); _saving=false; });
      _message('Mesure enregistrée dans le dossier de métré.');
    }catch(_){
      if(itemId!=null){try{await widget.client.from('takeoff_items').delete().eq('id',itemId);}catch(_){}}
      if(mounted){setState(() { _saving=false; _points.clear(); });_message('La mesure n’a pas pu être enregistrée. Vérifiez vos permissions.');}
    }
  }
  void _message(String text)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));

  @override Widget build(BuildContext context){
    final scale=_scaleMeters==null||_scalePixels==null?'Échelle non calibrée':'Échelle calibrée · '+(_scaleMeters!/_scalePixels!).toStringAsPrecision(4)+' m/unité écran';
    return Scaffold(
      appBar:AppBar(title:Text(widget.document['title'].toString(),maxLines:1,overflow:TextOverflow.ellipsis),actions:[
        if(_pageCount>1)PopupMenuButton<int>(tooltip:'Changer de page',onSelected:_renderPage,itemBuilder:(_)=>List.generate(_pageCount,(i)=>PopupMenuItem(value:i+1,child:Text('Page '+(i+1).toString()))),icon:const Icon(Icons.layers_outlined)),
      ]),
      body:Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(12,8,12,4),child:Row(children:[
          Expanded(child:Text('Page $_pageNumber / $_pageCount',style:Theme.of(context).textTheme.labelLarge)),
          Text(scale,style:Theme.of(context).textTheme.labelSmall?.copyWith(color:_scaleMeters==null?Theme.of(context).colorScheme.error:Theme.of(context).colorScheme.primary)),
        ])),
        Padding(padding:const EdgeInsets.fromLTRB(14,2,14,6),child:Text(
          _tool==_PlanTool.calibrate?'Touchez deux points dont la distance réelle est connue pour définir l’échelle.':
          _tool==_PlanTool.length?'Touchez les deux extrémités d’une longueur à relever.':
          _tool==_PlanTool.area?'Touchez les sommets du contour, puis terminez la surface.':
          'Touchez chaque symbole à compter, puis enregistrez le total.',
          textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodySmall,
        )),
        Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:6),child:SegmentedButton<_PlanTool>(
          segments:const[
            ButtonSegment(value:_PlanTool.calibrate,icon:Icon(Icons.tune),label:Text('Échelle')),
            ButtonSegment(value:_PlanTool.length,icon:Icon(Icons.straighten),label:Text('Longueur')),
            ButtonSegment(value:_PlanTool.area,icon:Icon(Icons.square_foot),label:Text('Surface')),
            ButtonSegment(value:_PlanTool.count,icon:Icon(Icons.pin_drop_outlined),label:Text('Compter')),
          ],
          selected:{_tool},onSelectionChanged:(s)=>setState(() { _tool=s.first; _points.clear(); }),
        )),
        Expanded(child:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(_error!,textAlign:TextAlign.center))):InteractiveViewer(
          minScale:0.7,maxScale:6,boundaryMargin:const EdgeInsets.all(80),
          child:Center(child:SizedBox(width:_canvasWidth,height:_pageHeight,child:GestureDetector(
            behavior:HitTestBehavior.opaque,onTapDown:(d)=>_tap(d.localPosition),
            child:Stack(fit:StackFit.expand,children:[Image.memory(_pageBytes!,fit:BoxFit.fill),CustomPaint(painter:_PlanMarkupPainter(points:_points,tool:_tool,pageWidth:_canvasWidth,pageHeight:_pageHeight))]),
          ))),
        )),
        if(_points.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Text(_points.length.toString()+' point(s) sélectionné(s) · Touchez le plan pour continuer',style:Theme.of(context).textTheme.bodySmall)),
        SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(12,8,12,12),child:Row(children:[
          OutlinedButton.icon(onPressed:_points.isEmpty?null:()=>setState(()=>_points.clear()),icon:const Icon(Icons.undo),label:const Text('Effacer')),
          const SizedBox(width:8),
          Expanded(child:FilledButton.icon(
            onPressed:_saving?null:_tool==_PlanTool.area?_finishArea:_tool==_PlanTool.count?_finishCount:_tool==_PlanTool.calibrate?_calibrate:null,
            icon:Icon(_tool==_PlanTool.area?Icons.check:_tool==_PlanTool.count?Icons.save:_tool==_PlanTool.calibrate?Icons.tune:Icons.info_outline),
            label:Text(_tool==_PlanTool.area?'Terminer la surface':_tool==_PlanTool.count?'Enregistrer le comptage':_tool==_PlanTool.calibrate?'Calibrer (2 points)':'Tracer 2 points'),
          )),
        ]))),
      ]),
    );
  }
}
class _PlanMarkupPainter extends CustomPainter {
  const _PlanMarkupPainter({required this.points,required this.tool,required this.pageWidth,required this.pageHeight});
  final List<Offset> points;final _PlanTool tool;final double pageWidth,pageHeight;
  @override void paint(Canvas canvas,Size size){
    if(points.isEmpty)return;
    final stroke=Paint()..color=const Color(0xFFFF8A00)..strokeWidth=3..style=PaintingStyle.stroke;
    final fill=Paint()..color=const Color(0x44FF8A00)..style=PaintingStyle.fill;
    final mapped=points.map((p)=>Offset(p.dx*pageWidth,p.dy*pageHeight)).toList();
    if(mapped.length>1){
      final path=Path()..moveTo(mapped.first.dx,mapped.first.dy);
      for(final p in mapped.skip(1)){path.lineTo(p.dx,p.dy);}
      if(tool==_PlanTool.area&&mapped.length>=3){path.close();canvas.drawPath(path,fill);}
      canvas.drawPath(path,stroke);
    }
    final dot=Paint()..color=const Color(0xFFB45309);
    for(final p in mapped){canvas.drawCircle(p,5,dot);canvas.drawCircle(p,8,stroke);}
  }
  @override bool shouldRepaint(covariant _PlanMarkupPainter old)=>true;
}
