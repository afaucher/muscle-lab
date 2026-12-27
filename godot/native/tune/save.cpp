#include "gaitfile.h"
#include <cstdio>
#include <random>
#include <cstring>
#include <map>
// save k=v ... : survival over 8 directions x 3 strengths x N
int main(int c,char**v){ mjModel*m=mj_loadModel("demon.mjb",0); MuscleBody::prepare(m); std::string j((std::istreambuf_iterator<char>(*new std::ifstream("demon.json"))),{}); size_t p=j.find("\"stand\":")+9; MuscleBody s; s.init(m); Eigen::VectorXd h(s.n); for(int i=0;i<s.n;i++){ h[i]=strtod(j.c_str()+p,0); p=j.find(',',p)+1; }
 std::map<std::string,double> o; for(int i=1;i<c;i++){ char*e=strchr(v[i],'='); o[std::string(v[i],e-v[i])]=atof(e+1); } auto P=[&](const char*k,double d){ return o.count(k)?o[k]:d; };
 int N=P("n",1),tot=0,all=0; double Js[]={20,27,35}; for(double J:Js){ int ok=0; for(int d=0;d<8;d++) for(int t=0;t<N;t++){ std::mt19937 r(t*31+d); std::normal_distribution<double> g; Eigen::VectorXd q=h; for(int i=0;i<s.n;i++) if(!s.isRoot[i]) q[i]+=.02*g(r); mj_resetData(m,s.d); s.health.setOnes(); q=s.start(q); s.rescueSteps=P("rs",1); s.autostep=!P("nostep",0); s.useBare=P("bare",0); s.rescue=P("walkset",0)?Gait():saving(); if(getenv("GAIT")) loadGait(getenv("GAIT"),s.rescue); for(auto&k:o) for(int i=0;i<Gait::N;i++) if(k.first==gaitInfo[i].name) s.rescue.data()[i]=k.second; if(o.count("swing")) s.rescue.swing[0]=s.rescue.swing[1]=o["swing"]; if(o.count("post")) { s.gait.width=o["post"]; } bool f=0; double a=6.283*d/8; for(int k=0;k<400;k++){ if(k==30) s.pushes.push_back({s.bTorso,{J/.15*cos(a),J/.15*sin(a),0},Eigen::Map<Eigen::Vector3d>(m->body_ipos+3*s.bTorso),.15}); s.tick(q,0); if(s.d->subtree_com[2]<.6){f=1;break;} } ok+=!f; } printf("%.0f Ns %d/%d  ",J,ok,8*N); tot+=ok; all+=8*N; } printf(" total %d/%d",tot,all); for(int i=1;i<c;i++) printf(" %s",v[i]); puts(""); }
