using System; using System.Collections.Generic; using System.Globalization; using System.IO; using System.Linq; using RallyCar; using UnityEngine;
static class P {
 static StreamWriter w; static string F(float f){return f.ToString("R",CultureInfo.InvariantCulture);} 
 static string E(string s){return s.Replace("\\","\\\\").Replace("\n","\\n").Replace("\t","\\t");}
 static void L(params object[] a){w.Write(string.Join("\t",a.Select(x=>x is float f?F(f):x is string s?E(s):x is bool b?(b?"1":"0"):Convert.ToString(x,CultureInfo.InvariantCulture)))+"\n");}
 static object[] Spec(CarSpec s){return new object[]{s.Mass,s.Torque,s.Redline,s.FinalDrive,s.Grip,s.Brakes,s.Damper,s.AntiRoll,s.MassHeight,s.OffRoad,s.Cylinders,s.Depth,s.Rough,s.Turbo,s.Loud,s.Flames,s.ShiftTime,s.Spool,s.PipeSize,s.Diesel,s.AntiLag};}
 static uint Crc(string s){uint c=~0u;foreach(byte b in System.Text.Encoding.UTF8.GetBytes(s)){c^=b;for(int k=0;k<8;k++)c=(c>>1)^(0xEDB88320u&(0u-(c&1u)));}return ~c;} static void St(){string x=Profile.Export();L("state",Profile.Coins,x.Length,Crc(x),Environment.GetEnvironmentVariable("CHEIO")==null?"":x);}
 static Dictionary<string,object>[] dev={new Dictionary<string,object>(),new Dictionary<string,object>()};
 static void Main(string[] a){
  w=new StreamWriter(a[0]);
  foreach(var c in CarSpec.All){var k=Kit.Of(c);L("car",c.Key,c.Price,string.Join(",",c.Look),c.Wing,k.Engine,k.Turbo,k.Tyres,k.Weight,k.Swap1,k.Swap2,k.Cyl1,k.Cyl2,k.Force1,k.Force2);L(new object[]{"stock"}.Concat(Spec(c)).ToArray());}
  foreach(var m in MapInfo.All)L("map",m.Key,m.Price,m.Laps,m.Reward);
  var r=new System.Random(4);
  for(int i=0;i<CarSpec.All.Length;i++){for(int p=0;p<8;p++)for(int l=0;l<=CarParts.Top(p);l++)L("part",i,p,l,CarParts.Price(CarSpec.All[i],p,l),CarParts.LevelName(CarSpec.All[i],p,l),CarParts.Effect(CarSpec.All[i],p,l));
   for(int n=0;n<12;n++){var q=new CarParts();for(int p=0;p<8;p++)q.Owned[p]=q.Fitted[p]=n==0?CarParts.Top(p):r.Next(CarParts.Top(p)+1);L(new object[]{"apply",i,q.Save()}.Concat(Spec(q.Apply(CarSpec.All[i]))).ToArray());}}
  for(int m=0;m<MapInfo.All.Length;m++)for(int n=0;n<40;n++){int pos=r.Next(1,9),d=r.Next(3),lap=new[]{1,2,3,5,10}[r.Next(5)],riv=r.Next(8);bool rec=r.Next(2)==0;L("reward",m,pos,d,rec,lap,riv,Profile.Reward(pos,MapInfo.All[m],(Difficulty)d,rec,lap,riv));}
  foreach(int s in new[]{1,77,123456,999999})L("names",s,string.Join(";",Nicknames.Draw(CarSpec.All.Length,s)));
  foreach(var t in new[]{"","1,2,3","3,1,2,4,0,5,9,42,1,2","3,1,2,4,0,5,9,42,1,2,1,2,3,1,3,2","3,1,2,4,0,5,9,420,1,2","x,1,2,4,0,5,9,4,1,2"," 3 ,+1,2,4,0,5,9,42,1,2","0,0,0,0,0,0,0,0,0,0,22,0,0,0,0,0"})L("look",3,t,CarLook.Load(t,CarSpec.All[3]).Save());
  // Roteiro: dois aparelhos e um banco de mentira; cada linha e uma acao com o resultado esperado.
  string bank="";int rev=0;int[] known={0,0};bool[] inside={false,false};
  for(int d=0;d<2;d++){PlayerPrefs.Swap(dev[d]);PlayerPrefs.SetInt("rally.nomes",5+d);PlayerPrefs.SetString("rally.aparelho",d==0?"aaaaa":"bbbbb");
    if(d==1){PlayerPrefs.SetString("rally.carros","muscle,seda");PlayerPrefs.SetString("rally.pecas.seda","21000000-10000000");}
    L("dev",d);foreach(var kv in PlayerPrefs.Swap(dev[d]))L("set",kv.Key,kv.Value is int?"i":"s",kv.Value.ToString());PlayerPrefs.Swap(dev[d]);Profile.Load();L("load");St();}
  int cur=1;
  for(int n=0;n<1500;n++){
   int op=r.Next(24);
   if(op==0){cur=1-cur;PlayerPrefs.Swap(dev[cur]);Profile.Load();L("dev",cur);L("load");}
   else if(op==1){int i=r.Next(CarSpec.All.Length);L("buycar",i,Profile.BuyCar(i));}
   else if(op==2){int i=r.Next(MapInfo.All.Length);L("buymap",i,Profile.BuyMap(i));}
   else if(op<6){int i=r.Next(CarSpec.All.Length),p=r.Next(8),l=r.Next(1,CarParts.Top(p)+1);L("buypart",i,p,l,Profile.BuyPart(i,p,l));}
   else if(op==6){int i=r.Next(CarSpec.All.Length);if(Profile.OwnsCar(i)){int p=r.Next(8),l=r.Next(5);Profile.FitPart(i,p,l);L("fit",i,p,l);}}
   else if(op<9){int c=r.Next(3000);Profile.Earn(c,op==8);L("earn",c,op==8);}
   else if(op==9){int i=r.Next(CarSpec.All.Length),p=r.Next(10),y=r.Next(2)*2-1;Profile.Look(i).Step(p,y);Profile.SaveLook(i);L("look+",i,p,y);}
   else if(op==10){int i=r.Next(CarSpec.All.Length);Profile.ResetLook(i);L("reset",i);}
   else if(op==11){int i=r.Next(CarSpec.All.Length);Profile.PickCar(i);L("pick",i);}
   else if(op==12){int i=r.Next(MapInfo.All.Length);Profile.PickMap(i);L("pickmap",i);}
   else if(op==13){int q=r.Next(3);Profile.SetLevel((Difficulty)q);L("level",q);}
   else if(op==14){Profile.StepRivals(1);Profile.StepLaps(-1);L("steps");}
   else if(op==15){float v=(float)r.NextDouble();Profile.SetVolume(v,true);Profile.SetEngineVolume(1-v,true);L("volume",v);}
   else if(op==16){int m=r.Next(MapInfo.All.Length),l=new[]{0,1,2,3,5,10}[r.Next(6)];float t=30f+(float)r.NextDouble()*300f;string end=m==0?"":"."+MapInfo.All[m].Key;
     foreach(var k in new[]{"rally.melhorVolta"+end,"rally.melhorCorrida"+end+Profile.LapSuffix(MapInfo.All[m],l)}){float o=PlayerPrefs.GetFloat(k,0);if(o<=0||t<o){PlayerPrefs.SetFloat(k,t);Profile.Later();}}L("record",m,l,t);}
   else if(op==17){Profile.Flush();L("flush");}
   else if(op<21){ // entra (ou entra de novo) na conta
     if(op==20&&rev>0&&r.Next(4)==0){bank="";rev=0;L("bank",false);}
     string tag=r.Next(12)==0?"bia":"ana";
     if(tag=="bia"){int rv=3;string dt="rally.moedas=700\nrally.carros=muscle,cupe\nrally.pecas.cupe=11111111-00000000\nrally.recordes=Volta:61000,Corrida.v3:200500,lixo:3";bool x=Profile.EnterAccount(tag,rv,dt);L("enter",tag,rv,dt,x);inside[cur]=false;}
     else{bool x=Profile.EnterAccount(tag,rev,bank);L("enter",tag,rev,"@",x);known[cur]=rev;inside[cur]=true;}}
   else if(op<23){ if(inside[cur]){string t=Profile.Send();L("send",t.Length,Crc(t));if(known[cur]==rev){bank=t;L("bank",true);rev++;if(r.Next(3)>0){known[cur]=rev;Profile.MarkSaved(rev,true);L("saved",rev,true);}}}}
   else {Profile.LeaveAccount();inside[cur]=false;L("leave");}
   St();
  }
  // Conta cheia: o texto tem de caber no banco.
  PlayerPrefs.Swap(new Dictionary<string,object>());Profile.Load();L("dev",2);L("set","rally.aparelho","s","aaaaa");PlayerPrefs.SetString("rally.aparelho","aaaaa");L("load");Profile.Earn(9000000);L("earn",9000000,false);
  for(int i=0;i<CarSpec.All.Length;i++){L("buycar",i,Profile.BuyCar(i));if(i%2==0){Profile.Look(i).Step(7,1);Profile.SaveLook(i);L("look+",i,7,1);}else{Profile.SaveLook(i);L("savelook",i);}for(int p=0;p<8;p++)if(i%3>0)L("buypart",i,p,CarParts.Top(p),Profile.BuyPart(i,p,CarParts.Top(p)));}
  for(int m=0;m<MapInfo.All.Length;m++)foreach(int l in Profile.LapChoices){string end=m==0?"":"."+MapInfo.All[m].Key;float t=100.123f+m+l;foreach(var k in new[]{"rally.melhorVolta"+end,"rally.melhorCorrida"+end+Profile.LapSuffix(MapInfo.All[m],l)}){float o=PlayerPrefs.GetFloat(k,0);if(o<=0||t<o){PlayerPrefs.SetFloat(k,t);Profile.Later();}}L("record",m,l,t);}
  Profile.Flush();L("flush");string z=Profile.Send();L("send",z.Length,Crc(z));L("bank",true);Console.WriteLine("cheia: "+z.Length);
  bool q2=Profile.EnterAccount("nova",1,z);L("enter","nova",1,"@",q2);St();
  w.Close();
 }}
