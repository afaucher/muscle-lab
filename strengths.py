"""Measured and published muscle strengths, and how this body compares.
Arm: Saul et al. 2015 Table 3 (N, optimal fibre cm). Leg: Rajagopal et al. 2016 Table II.
Cross-sections, cadaver: Murray et al. 2000 (elbow), Ward et al. 2009 Table 3 (leg), cm2."""
REF={"DELT1":(1218.9,9.8),"DELT2":(1103.5,10.8),"DELT3":(201.6,13.7),"SUPSP":(499.2,6.8),"INFSP":(1075.8,7.6),"SUBSC":(1306.9,8.7),"TMIN":(269.5,7.4),"TMAJ":(144.0,16.2),"PECM1":(444.3,14.4),"PECM2":(658.3,13.8),"PECM3":(498.1,13.8),"LAT1":(290.5,25.4),"LAT2":(317.5,23.2),"LAT3":(189.0,27.9),"CORB":(208.2,9.3),"TRIlong":(771.8,13.4),"TRIlat":(717.5,11.4),"TRImed":(717.5,11.4),"BIClong":(525.1,11.6),"BICshort":(316.8,13.2),"BRA":(1177.4,8.6),"BRD":(276.0,17.3),
"addbrev":(626,10.3),"addlong":(917,10.8),"addmagDist":(597,17.7),"addmagIsch":(597,15.6),"addmagMid":(597,13.8),"addmagProx":(597,10.6),"bflh":(1313,9.8),"bfsh":(557,11.0),"edl":(603,6.9),"ehl":(286,7.5),"fdl":(423,4.5),"fhl":(908,5.3),"gaslat":(1575,5.9),"gasmed":(3116,5.1),"glmax1":(984,14.7),"glmax2":(1406,15.7),"glmax3":(948,16.7),"glmed1":(1093,7.3),"glmed2":(765,7.3),"glmed3":(871,7.3),"glmin1":(374,6.8),"glmin2":(395,5.6),"glmin3":(447,3.8),"grac":(281,22.8),"iliacus":(1021,10.7),"perbrev":(521,4.5),"perlong":(1115,5.1),"piri":(1030,2.6),"psoas":(1427,11.7),"recfem":(2192,7.6),"sart":(249,40.3),"semimem":(2201,6.9),"semiten":(591,19.3),"soleus":(6195,4.4),"tfl":(411,9.5),"tibant":(1227,6.8),"tibpost":(1730,3.8),"vasint":(1697,9.9),"vaslat":(5149,9.9),"vasmed":(2748,9.7)}
CSA={"BIClong":2.5,"BICshort":2.1,"BRA":5.4,"BRD":1.2,"TRIlong":4.3,"TRIlat":10.5,"PT":2.8,"ECRL":1.5,"psoas":7.7,"iliacus":9.9,"sart":1.9,"recfem":13.5,"vaslat":35.1,"vasint":16.7,"vasmed":20.6,"grac":2.2,"addlong":6.5,"addbrev":5.0,"bflh":11.3,"bfsh":5.1,"semiten":4.8,"semimem":18.4,"tibant":10.9,"ehl":2.7,"edl":5.6,"perlong":10.4,"perbrev":4.9,"gasmed":21.1,"gaslat":9.7,"soleus":51.8,"fhl":6.9,"fdl":4.4,"tibpost":14.4}
def apply(m,fibres=False):
    """Set this body's peak forces (and, if asked, fibre lengths) to the published values."""
    import mujoco,re,numpy as np
    for i in range(m.nu):
        b=re.sub(r"_[rl]$","",mujoco.mj_id2name(m,mujoco.mjtObj.mjOBJ_ACTUATOR,i))
        if b not in REF: continue
        F,L=REF[b]; p=m.actuator_gainprm[i]; lr=m.actuator_lengthrange[i]
        if fibres:
            L0=(lr[1]-lr[0])/(p[1]-p[0]); mid=lr[0]+(1-p[0])*L0                     # length at which the fibre is optimal stays put
            for q in (m.actuator_gainprm[i],m.actuator_biasprm[i]): q[0]=1-(mid-lr[0])/(L/100); q[1]=1+(lr[1]-mid)/(L/100)
        m.actuator_gainprm[i,2]=F; m.actuator_biasprm[i,2]=F
    return m

ARM_FIBRES=("BRD","BRA","DELT2","TRIlat","TRImed","CORB")
def tune(m,forces=True,slack=True,fibres=True,rest=1.05):
    """Correct the supplied body: published peak forces; published fibre lengths where the arm's were far off; and no
    muscle already over-stretched when standing relaxed (the abs were 39% too long and bent the trunk with 98 Nm)."""
    import mujoco,re,numpy as np
    from muscle_pose import MusclePose,target
    name=lambda i: re.sub(r"_[rl]$","",mujoco.mj_id2name(m,mujoco.mjtObj.mjOBJ_ACTUATOR,i))
    if fibres:
        for i in range(m.nu):
            if name(i) in ARM_FIBRES:
                L=REF[name(i)][1]/100; lr=m.actuator_lengthrange[i]; p=m.actuator_gainprm[i].copy(); L0=(lr[1]-lr[0])/(p[1]-p[0]); mid=lr[0]+(1-p[0])*L0
                for q in (m.actuator_gainprm[i],m.actuator_biasprm[i]): q[0]=1-(mid-lr[0])/L; q[1]=1+(lr[1]-mid)/L
    if forces: apply(m)
    if slack:
        c=MusclePose(m); d=c.d; d.qpos[:]=c.full(target(c,{}))[0]; mujoco.mj_forward(m,d); lr=m.actuator_lengthrange; p=m.actuator_gainprm; L0=(lr[:,1]-lr[:,0])/(p[:,1]-p[:,0]); nl=p[:,0]+(d.actuator_length-lr[:,0])/L0
        over=np.maximum(0,nl-rest)
        for q in (m.actuator_gainprm,m.actuator_biasprm): q[:,0]-=over; q[:,1]-=over
    return m
