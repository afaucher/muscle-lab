/* Wet muscle surface for three.js r128. Plain script; defines one global, MuscleShader.

   const MS=MuscleShader(THREE,renderer);
   MS.decorate(geometry,firstVertex,normals /n.bin/,fibres /fibres.bin/,seed)   real meshes, once at load
   MS.tube(...)                                                                 generated tubes, see below
   const mat=MS.material({activation:0,selected:0,seized:0,wetness:1,shade:1,tube:false});
   mat.set({activation:.6})                                                     change any of them later

   All pattern is a function of (a,b,s): which fibre you are on, and how far along it. Noise in that space is
   automatically stretched along the fibres, fans out where they fan and has no seam. The noise returns its own
   gradient, so relief costs no extra samples and there is no dFdx bump mapping. */
function MuscleShader(THREE,renderer){
const VERT_HEAD=`#include <common>
attribute vec4 aF;varying vec4 vF;varying vec3 vT,vB;varying vec3 vK;varying vec3 vM;
#ifdef MUSCLE_TUBE
attribute vec3 aT,aM;
#else
attribute vec4 aT;attribute vec2 aK;attribute float aM;
#endif`;
const VERT=`#include <begin_vertex>
vF=aF;{vec3 b=cross(normal,aT.xyz);vT=(modelViewMatrix*vec4(aT.xyz,0.)).xyz;vB=(modelViewMatrix*vec4(b,0.)).xyz;}
#ifdef MUSCLE_TUBE
{float l=max(length(aF.xy),1e-5);vK=vec3(-aF.y/l,aF.x/l,1.);vM=aM;}
#else
vK=vec3(aK,aT.w);vM=vec3(aM,0.,0.);
#endif`;
const HEAD=`#include <common>
uniform vec4 uMus;uniform float uShade;varying vec4 vF;varying vec3 vT,vB;varying vec3 vK;varying vec3 vM;
float mh(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
vec3 mh3(vec2 p){vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));q+=dot(q,q.yxz+33.33);return fract((q.xxy+q.yzz)*q.zyx);}
/* value noise: x = value 0..1, yzw = gradient */
vec4 mn(vec3 x){vec3 i=floor(x),f=x-i,u=f*f*(3.-2.*f),du=6.*f*(1.-f);
 float a=mh(i),b=mh(i+vec3(1,0,0)),c=mh(i+vec3(0,1,0)),d=mh(i+vec3(1,1,0)),e=mh(i+vec3(0,0,1)),f1=mh(i+vec3(1,0,1)),g=mh(i+vec3(0,1,1)),h=mh(i+vec3(1,1,1));
 float k1=b-a,k2=c-a,k3=e-a,k4=a-b-c+d,k5=a-c-e+g,k6=a-b-e+f1,k7=-a+b+c-d+e-f1-g+h;
 return vec4(a+k1*u.x+k2*u.y+k3*u.z+k4*u.x*u.y+k5*u.y*u.z+k6*u.z*u.x+k7*u.x*u.y*u.z,
  du*vec3(k1+k4*u.y+k6*u.z+k7*u.y*u.z,k2+k5*u.z+k4*u.x+k7*u.z*u.x,k3+k6*u.x+k5*u.y+k7*u.x*u.y));}
/* fascicles: cells across the fibres whose walls drift as you go along. x = distance to the wall, yz = its gradient, w = id */
vec4 cell(vec2 p,float s){vec2 i=floor(p),f=p-i;float d1=9.,d2=9.,id=0.;vec2 g1=vec2(0),g2=vec2(0);
 for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 c=vec2(x,y);vec3 r=mh3(i+c+17.);vec2 v=c+.5+.36*sin(r.xy*6.283+s*(r.z-.35)*1.7+vec2(0,1.6))-f;float d=dot(v,v);
  if(d<d1){d2=d1;g2=g1;d1=d;g1=v;id=r.z;}else if(d<d2){d2=d;g2=v;}}
 d1=sqrt(d1);d2=sqrt(d2);return vec4(d2-d1,g1/max(d1,1e-3)-g2/max(d2,1e-3),id);}`;
/* pattern and colour. mR roughness, mG relief gradient, mW wet film, mP pooled wetness, mE film of epimysium, mTen tendon */
const COLOR=`float act=clamp(uMus.x+vM.y,0.,1.),selK=uMus.y,seize=clamp(uMus.z+vM.z,0.,1.),wet=uMus.w,seed=vF.w,ao=vK.z,cav=smoothstep(.03,.62,ao);
 vec3 P=vF.xyz;P.xy+=seed*.731+vec2(0,.37);
 float fw=length(fwidth(vF.xy))+1e-6;
 vec4 big=mn(P*vec3(34.,34.,21.));
 P.xy+=(1.-.6*seize)*(.0009*big.yz+.00016*sin(P.z*190.+big.x*17.+vec2(0,2.)));
 vec4 mac=mn(P*vec3(105.,105.,11.)+5.);
 float l1=1.-smoothstep(.16,.5,fw*310.),lc1=1.-smoothstep(.07,.3,fw*310.),l2=1.-smoothstep(.15,.45,fw*760.),l3=1.-smoothstep(.15,.45,fw*2300.);
 vec4 cl=l1>0.?cell(P.xy*310.,P.z*19.):vec4(.45,0,0,.5);
 vec4 f2=l2>0.?mn(P*vec3(760.,760.,26.)):vec4(.5,0,0,0);
 vec4 f3=l3>0.?mn(P*vec3(2300.,2300.,95.)):vec4(.5,0,0,0);
 float bx=min(cl.x/.62,1.),pil=bx*(2.-bx),gv=.25+.75*smoothstep(.3,.7,mac.x*.5+big.x*.5),cr=(1.-smoothstep(.0,.26,cl.x))*gv*lc1;
 float b2=2.*f2.x-1.,bs=b2<0.?-1.:1.;b2=abs(b2);
 /* tendon runs into the belly in fingers along the fibres */
 float edge=vM.x+(mac.x-.5)*.5*smoothstep(0.,.15,vM.x)+((f2.x-.5)*.35*l2+(cl.w-.5)*.35*l1)*smoothstep(.02,.3,vM.x),mTen=smoothstep(.36,.62,edge),bel=1.-mTen;
 float film=smoothstep(.56,.86,mn(P*vec3(58.,58.,15.)+31.).x+.3*vM.x+.22*(b2-.6)*l2)*bel;
 float tex=mix(.62,mix(1.-.42*gv,1.,pil)*mix(.62,1.,mix(.6,b2,l2))*mix(1.,.72+.56*f3.x,l3),l1);
 vec3 alb=mix(vec3(.058,.0018,.0026),vec3(.27,.0135,.0105),smoothstep(.25,1.,tex));
 alb=mix(alb,alb*vec3(.86,1.75,1.5),smoothstep(.3,.75,mac.x)*.75);
 alb*=(.8+.4*mix(.5,cl.w,l1))*(.78+.44*big.x);alb=mix(alb,alb*vec3(.72,1.35,1.05),fract(seed*7.3)*.8);
 alb=mix(alb,vec3(.045,.0016,.004),cr*l1*.6);
 float str=smoothstep(.22,.78,mac.x);alb*=.74+.42*str;
 float peri=max(l2*smoothstep(.70,.92,f2.x)*smoothstep(.35,.7,mac.x),.6*lc1*smoothstep(.62,.8,cl.w)*smoothstep(.03,.12,cl.x)*(1.-smoothstep(.12,.3,cl.x)));
 alb=mix(alb,vec3(.46,.23,.17),peri*.38);
 float fat=l2*(1.-smoothstep(.05,.3,cl.x))*smoothstep(.7,.86,big.x)*smoothstep(.5,.72,f2.x)*bel;alb=mix(alb,vec3(.66,.44,.2),fat*.5);
 float ves=0.;if(l1>0.){vec4 vn1=mn(P*vec3(62.,62.,17.)+77.);vec3 vg=vn1.yzw*vec3(62.,62.,17.);float g=length(vg)+8.;ves=(1.-smoothstep(.0002,.00055,abs(vn1.x-.5)/g))*smoothstep(.56,.66,mac.x*.35+big.x*.65)*smoothstep(1.2,3.5,length(vg.xy)/(abs(vg.z)+1.))*lc1*bel;}
 alb=mix(alb,vec3(.09,.002,.012),ves*.8);
 alb=mix(alb,vec3(.36,.17,.17),film*(.08+.16*b2));
 {vec3 hot=act<.5?mix(vec3(.2,.02,.02),vec3(.92,.12,.03),act*2.):mix(vec3(.92,.12,.03),vec3(1.,.56,.09),act*2.-1.);
  float k=smoothstep(.02,.45,act);alb=mix(alb,hot*mix(vec3(.5,.12,.07),vec3(1.1),smoothstep(.42,.95,tex))*mix(vec3(.74,.42,.34),vec3(1.05),mix(str,1.,.25))*(1.-.6*cr),k*.92);}
 {float lm=clamp(alb.r*3.6,0.,1.);alb=mix(alb,mix(vec3(.035,.004,.03),mix(vec3(.13,.045,.22),vec3(.36,.27,.46),smoothstep(.45,.95,b2)*l2),lm)*(.7+.45*str),seize*.86);}
 vec3 tc=mix(vec3(.50,.36,.22),vec3(.80,.70,.54),smoothstep(.15,.8,b2*.55+mac.x*.45));tc*=.86+.2*f3.x;tc=mix(tc,vec3(.62,.25,.19),(1.-smoothstep(.55,.95,edge))*.55);
 alb=mix(alb,tc,mTen);
 alb*=mix(vec3(.2,.045,.05),vec3(1),mix(cav,1.,.25*mTen));alb*=uShade;
 diffuseColor.rgb=alb;
 float mP=clamp(cr*l1*.8+(1.-cav)*.5+smoothstep(.55,.8,big.x)*.7,0.,1.)*wet;
 float hk=(1.+.5*act+.7*seize)*(1.-.55*film);
 vec3 mG=mac.yzw*vec3(105.,105.,11.)*.00125*(1.-.5*mTen)
  +l1*bel*hk*vec3(cl.yz*(2.*(1.-bx)/.62*step(cl.x,.62)*310.*.00034),0.)
  +l2*hk*bs*2.*f2.yzw*vec3(760.,760.,26.)*mix(.000085,.00011,mTen)
  +l3*f3.yzw*vec3(2300.,2300.,95.)*.00003;
 vec3 mGs=mac.yzw*vec3(105.,105.,11.)*.00125+l1*bel*hk*.55*vec3(cl.yz*(2.*(1.-bx)/.62*step(cl.x,.62)*310.*.00034),0.)+l2*.3*hk*bs*2.*f2.yzw*vec3(760.,760.,26.)*.00009;`;
const ROUGH=`float roughnessFactor=mix(mix(.62,.40,wet),mix(.5,.36,wet),mTen);roughnessFactor=clamp(roughnessFactor+(b2-.5)*.12-.08*film+(1.-l1)*.05,.2,1.);`;
const NORMAL=`vec3 mS=normal,mT=normalize(vT-dot(vT,normal)*normal),mB=normalize(vB);
 {vec3 g=mB*dot(mG.xy,vK.xy)+mT*mG.z;normal=normalize(normal-(g-dot(g,normal)*normal));}`;
const CCN=`#include <clearcoat_normal_fragment_begin>
 {vec3 g=mB*dot(mGs.xy,vK.xy)+mT*mGs.z;g*=1.-.35*mP;clearcoatNormal=normalize(mS-(g-dot(g,mS)*mS));}`;
const PHYS=`#include <lights_physical_fragment>
 material.specularColor=mix(vec3(.030,.0085,.0075),vec3(.045,.040,.032),max(mTen,.45*film));
 material.clearcoat=wet*mix(mix(.22,1.,smoothstep(.34,.6,big.x*.7+mac.x*.3+.15*film)),.5,mTen)*mix(.35,1.,cav);
 material.clearcoatRoughness=clamp(mix(.21,.075,mP)+.10*mTen+geometryRoughness*.5,.06,1.);`;
/* bend the reflection so that image light also streaks across the fibres */
const MAPS=`vec3 mKeep=geometry.normal;{vec3 t=normalize(cross(mT,geometry.viewDir)+1e-5),n=cross(t,mT);n*=dot(n,mKeep)<0.?-1.:1.;geometry.normal=normalize(mix(mKeep,n,.45));}
 #include <lights_fragment_maps>
 geometry.normal=mKeep;
 /* keep the bright glints of the room, drop its grey haze: meat is dark and saturated between highlights */
 clearcoatRadiance*=.12+1.15*smoothstep(.25,2.6,clearcoatRadiance.g);radiance*=.35+.65*smoothstep(.2,2.,radiance.g);`;
const END=`#include <lights_fragment_end>
 {vec3 V=geometry.viewDir;float nv=clamp(dot(mS,V),0.,1.),fr=pow(1.-nv,3.),open=mix(.12,1.,cav);
 reflectedLight.indirectDiffuse*=mix(.3,1.,ao);reflectedLight.indirectSpecular*=open*mix(.4,1.,smoothstep(0.,.5,ao))*(1.-.6*fr);reflectedLight.directSpecular*=open;reflectedLight.directDiffuse*=mix(.5,1.,cav);
 #if NUM_DIR_LIGHTS>0
 vec3 L=directionalLights[0].direction,lc=directionalLights[0].color;
 /* a soft lamp beside the viewer, seen only in the wet film, so there is a wet edge from every angle */
 {vec3 H=normalize(normalize(vec3(-.62,.42,.66))+V);float cn=max(dot(clearcoatNormal,H),0.),r=material.clearcoatRoughness,a2=r*r*r*r+2e-5,q=cn*cn*(a2-1.)+1.;reflectedLight.directSpecular+=lc*material.clearcoat*open*min(a2/(q*q),80.)*.05;}float nl=dot(mS,L),nb=max(dot(normal,L),0.);
 /* highlight stretched across the fibres (anisotropic GGX) */
 {vec3 H=normalize(L+V);float at=max(.07,roughnessFactor*.42),ab=roughnessFactor*1.25,th=dot(mT,H),bh=dot(mB,H),nh=max(dot(normal,H),0.);
  float q=th*th/(at*at)+bh*bh/(ab*ab)+nh*nh,D=1./(at*ab*q*q),F=.04+.9*pow(1.-max(dot(L,H),0.),5.);
  reflectedLight.directSpecular+=lc*mix(vec3(1.,.62,.55),vec3(1.,.95,.85),mTen)*D*F*.25*nb/max(mix(nb,nv,.5),.18)*open*mix(.55,.8,mTen)*(.35+.65*wet);}
 /* red light carried past the shadow edge, and through grazing skin of film */
 {float w=max(0.,(nl+.5)/1.5),d=max(0.,nl);vec3 sc=mix(vec3(1.,.13,.07),vec3(.9,.55,.33),mTen);sc=mix(sc,vec3(.62,.25,.8),seize*bel);
  reflectedLight.directDiffuse+=lc*(w*w-d*d*.55)*max(alb,vec3(.06,.0,.0))*sc*.42*mix(.35,1.,cav);}
 #endif
 reflectedLight.indirectDiffuse+=(film*(.02+.2*fr))*vec3(.55,.66,.85)*.5*open;
 float hotK=smoothstep(.25,1.,act)*bel;totalEmissiveRadiance+=alb*hotK*.42;
 totalEmissiveRadiance+=selK*(vec3(1.,.42,.10)*(.055+.75*pow(1.-nv,2.5))*mix(.4,1.,cav)+alb*.45);
 totalEmissiveRadiance+=seize*bel*vec3(.16,.13,.42)*(.03+.4*fr);}`;
const CK='wet-muscle-1';
let env;
/* a dark wet room: long soft strips give broken, streaky glints instead of round balls */
function studio(){if(env)return env;const e=new THREE.Scene;e.background=new THREE.Color(.014,.022,.025);
 const box=(c,x,y,z,w,h)=>{const m=new THREE.Mesh(new THREE.PlaneGeometry(w,h),new THREE.MeshBasicMaterial({color:new THREE.Color(...c),side:THREE.DoubleSide}));m.position.set(x,y,z);m.lookAt(0,0,0);e.add(m)};
 box([18,16.5,14],3.2,-4.4,3.6,.4,6);box([12,11.4,10],-3.6,-4,3.2,.3,6);box([2,3,3.4],-6,1,1.5,.5,6);box([2,3,3.4],6,1.5,1,.5,6);box([14,13,11],2.5,5,3.4,.38,6);box([11,10,9],-3,5,3.4,.3,6);box([7,6.6,6],0,-.6,7,4,.6);box([.8,.3,.2],0,-3,-5,6,2);
 const g=new THREE.PMREMGenerator(renderer);env=g.fromScene(e,.012).texture;g.dispose();return env}
function material(o={}){
 o={activation:0,selected:0,seized:0,wetness:1,shade:1,tube:false,...o};
 const U={uMus:{value:new THREE.Vector4(o.activation,o.selected,o.seized,o.wetness)},uShade:{value:o.shade}};
 const m=new THREE.MeshPhysicalMaterial({color:0xffffff,roughness:.45,clearcoat:1,clearcoatRoughness:.15,side:THREE.DoubleSide,envMap:o.envMap||studio(),envMapIntensity:o.envMapIntensity||.8});
 if(o.tube)m.defines.MUSCLE_TUBE='';
 m.customProgramCacheKey=()=>CK;
 m.onBeforeCompile=q=>{Object.assign(q.uniforms,U);const sub=(t,a,b)=>{if(!t.includes(a))throw Error('MuscleShader: this three.js has no '+a);return t.replace(a,()=>b)};
  q.vertexShader=sub(sub(q.vertexShader,'#include <common>',VERT_HEAD),'#include <begin_vertex>',VERT);
  let f=q.fragmentShader;for(const[a,b]of[['#include <common>',HEAD],['#include <color_fragment>',COLOR],['#include <roughnessmap_fragment>',ROUGH],['#include <normal_fragment_maps>',NORMAL],['#include <clearcoat_normal_fragment_begin>',CCN],['#include <lights_physical_fragment>',PHYS],['#include <lights_fragment_maps>',MAPS],['#include <lights_fragment_end>',END]])f=sub(f,a,b);
  q.fragmentShader=f};
 m.set=v=>{const u=U.uMus.value;if('activation'in v)u.x=v.activation;if('selected'in v)u.y=+v.selected;if('seized'in v)u.z=+v.seized;if('wetness'in v)u.w=v.wetness;if('shade'in v)U.uShade.value=v.shade;return m};
 m.fork=v=>material({...o,activation:U.uMus.value.x,selected:U.uMus.value.y,seized:U.uMus.value.z,wetness:U.uMus.value.w,shade:U.uShade.value,...v});
 return m}
/* Adds the fibre attributes to one muscle's geometry (needs position, normal and index already set).
   first = the muscle's first vertex in v.bin, N = Int8Array of n.bin, B = ArrayBuffer of fibres.bin */
function decorate(G,first,N,B,seed=0){
 const n=G.attributes.position.count,p=G.attributes.position.array,ix=G.index.array,I=new Int16Array(B,first*8,n*4),Y=new Uint8Array(B,first*8,n*8);
 const f=new Float32Array(n*4),t=new Float32Array(n*4),k=new Float32Array(n*2),w=new Float32Array(n),ten=new Float32Array(n),bi=new Float32Array(n*3),sd=(seed*.61803)%1;
 for(let i=0;i<n;i++){const x=N[(first+i)*4],y=N[(first+i)*4+1],z=N[(first+i)*4+2],ax=Math.abs(x),ay=Math.abs(y),az=Math.abs(z),l=Math.hypot(x,y,z)||1,X=x/l,Yy=y/l,Z=z/l;
  /* frame(): axis least aligned with the normal, first one wins a tie. cross(n,axis), then cross(n,that) */
  let u=ax<=ay&&ax<=az?[0,Z,-Yy]:ay<=az?[-Z,0,X]:[Yy,-X,0];const q=Math.hypot(...u)||1;u=u.map(c=>c/q);
  const v=[Yy*u[2]-Z*u[1],Z*u[0]-X*u[2],X*u[1]-Yy*u[0]],a=Y[i*8+6]/256*6.2831853,c=Math.cos(a),s=Math.sin(a),T=u.map((e,j)=>e*c+v[j]*s);
  f[i*4]=I[i*4]/16000;f[i*4+1]=I[i*4+1]/16000;f[i*4+2]=I[i*4+2]/16000;f[i*4+3]=sd;t.set(T,i*4);t[i*4+3]=Y[i*8+7]/255;ten[i]=N[(first+i)*4+3]/127;
  bi[i*3]=Yy*T[2]-Z*T[1];bi[i*3+1]=Z*T[0]-X*T[2];bi[i*3+2]=X*T[1]-Yy*T[0]}
 /* how fast a and b change across the fibres, so relief keeps its true slope */
 for(let i=0;i<ix.length;i+=3){const a=ix[i],b=ix[i+1],c=ix[i+2],e=[0,1,2].map(j=>p[b*3+j]-p[a*3+j]),g=[0,1,2].map(j=>p[c*3+j]-p[a*3+j]),ee=e[0]*e[0]+e[1]*e[1]+e[2]*e[2],eg=e[0]*g[0]+e[1]*g[1]+e[2]*g[2],gg=g[0]*g[0]+g[1]*g[1]+g[2]*g[2],D=ee*gg-eg*eg;if(D<1e-16)continue;const A=Math.sqrt(D);
  for(let h=0;h<2;h++){const x=f[b*4+h]-f[a*4+h],y=f[c*4+h]-f[a*4+h],r=(gg*x-eg*y)/D,s=(ee*y-eg*x)/D,q=[0,1,2].map(j=>e[j]*r+g[j]*s);for(const v of[a,b,c])k[v*2+h]+=A*(q[0]*bi[v*3]+q[1]*bi[v*3+1]+q[2]*bi[v*3+2])}
  w[a]+=A;w[b]+=A;w[c]+=A}
 for(let i=0;i<n;i++){let x=k[i*2]/(w[i]||1),y=k[i*2+1]/(w[i]||1);const l=Math.hypot(x,y),s=l>1.6?1.6/l:1;k[i*2]=x*s;k[i*2+1]=y*s}
 const A=(m,a,z)=>G.setAttribute(m,new THREE.BufferAttribute(a,z));A('aF',f,4);A('aT',t,4);A('aK',k,2);A('aM',ten,1);return G}
/* Tubes: fills the fixed attribute for `rings` rings of `sides` vertices starting at vertex `first`.
   radius = widest radius in metres, length = belly length in metres. F is a Float32Array of 4 per vertex. */
function tube(F,first,rings,sides,radius,length,seed){const sd=(seed*.61803)%1;
 for(let r=0;r<rings;r++)for(let k=0;k<sides;k++){const h=k/sides*6.2831853,j=(first+r*sides+k)*4;F[j]=Math.cos(h)*radius;F[j+1]=Math.sin(h)*radius;F[j+2]=r/(rings-1)*length;F[j+3]=sd}}
return{material,decorate,tube,studio}}
