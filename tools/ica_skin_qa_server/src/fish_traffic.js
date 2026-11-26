import fs from 'node:fs';

export const PATHS=JSON.parse(fs.readFileSync(new URL('../protocol/fish_paths.json',import.meta.url)));
const routes=new Map(PATHS.routes.map(route=>[route.id,route]));
export const MAX_REGULAR_FISH=12;
export const TRAFFIC_REVISION='native-paths-v2';

export function waveSeconds(room,now){
  const frozen=room.freezeStartedAt==null?0:Math.max(0,Math.min(now,room.freezeUntil)-room.freezeStartedAt);
  return Math.max(0,(now-room.start-(room.pausedMs||0)-frozen)/1000);
}

export function fishPosition(fish,time){
  const route=routes.get(fish.orbit),age=time-fish.appear;
  if(!route||age<0||age>=route.duration)return null;
  const frame=age*PATHS.fps,first=Math.min(Math.floor(frame/route.step),route.points.length-2);
  const a=route.points[first],b=route.points[first+1],fraction=(frame-first*route.step)/(Math.min((first+1)*route.step,route.frames-1)-first*route.step);
  return [a[0]+(b[0]-a[0])*fraction,a[1]+(b[1]-a[1])*fraction];
}

const onTable=p=>p&&p[0]>-20&&p[0]<660&&p[1]>100&&p[1]<1060;

// Choose an authored path, never move a live fish aside or change its animation.
// Brief crossings are natural; traveling on top of another fish is rejected.
export function planFish(room,type,time,age=0){
  let best=null,bestScore=Infinity;
  const start=(room.routeCursor||0)%PATHS.routes.length;
  for(let n=0;n<PATHS.routes.length;n++){
    const route=PATHS.routes[(start+n)%PATHS.routes.length];
    if(age>=route.duration-4)continue;
    const candidate={type,orbit:route.id,appear:Math.round((time-age)*100)/100,duration:route.duration};
    if(age>0&&!onTable(fishPosition(candidate,time)))continue;
    let score=0,blocked=false;
    for(const other of room.fish.values()){
      if(other.orbit===candidate.orbit&&Math.abs(other.appear-candidate.appear)<2.5){blocked=true;break;}
      const gap=Math.min(type===20||other.type===20?155:115,((PATHS.radii[type]||70)+(PATHS.radii[other.type]||70))*.8);
      let together=0;
      for(let dt=0;dt<=8;dt+=.25){
        const a=fishPosition(candidate,time+dt),b=fishPosition(other,time+dt);
        if(!onTable(a)||!onTable(b)){together=0;continue;}
        const distance=Math.hypot(a[0]-b[0],a[1]-b[1]);
        if(dt===0&&distance<gap){blocked=true;break;}
        together=distance<Math.min(gap,65)?together+.25:0;
        if(together>=1){blocked=true;break;}
        score+=Math.max(0,gap-distance);
      }
      if(blocked)break;
    }
    if(!blocked&&score<bestScore){best=candidate;bestScore=score;}
  }
  if(best)room.routeCursor=(PATHS.routes.findIndex(route=>route.id===best.orbit)+1)%PATHS.routes.length;
  return best;
}
