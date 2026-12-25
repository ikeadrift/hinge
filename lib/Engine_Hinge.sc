// Four chord voices and an independent melody share a stereo room.
Engine_Hinge : CroneEngine {
    var group, bus, mix, voices;

    *new { arg context, doneCallback;
        ^super.new(context, doneCallback)
    }

    *hingeDef {
        ^SynthDef(\hingeVoice, { |out=0, hz=220, pan=0, amp=0, glide=0.085,
            drift=0.35, warmth=0.56|
            var level = LagUD.kr(amp,0.068,0.18);
            var base = (hz.clip(24,6000).cpsmidi.lag(glide.max(0.004))).midicps;
            var f = base * (1 + (LFNoise2.kr(0.75) * drift.lag(0.12) * 0.006));
            var wave = VarSaw.ar(f,0,SinOsc.kr(0.21,pan*3,0.11,0.39)) * 0.57;
            var cutoff = (f*(1.7+(warmth.lag(0.08)*8.5))).clip(180,9800);
            var sig;
            wave = wave + (Saw.ar(f*(1.0007+(drift*0.004))) * 0.26) + (SinOsc.ar(f) * 0.54);
            sig = (LPF.ar(wave,cutoff) * 1.24).tanh;
            Out.ar(out,Pan2.ar(LeakDC.ar(sig)*level*0.21,pan))
        })
    }

    *mixDef {
        ^SynthDef(\hingeMix, { |in=0, out=0, level=0.7, space=0.22|
            var dry = In.ar(in,2);
            var room = FreeVerb2.ar(dry[0],dry[1],space.lag(0.08)*0.65,0.77,0.48);
            Out.ar(out,Limiter.ar(LeakDC.ar(room)*level.lag(0.025),0.87,0.006))
        })
    }

    alloc {
        Engine_Hinge.hingeDef.add;
        Engine_Hinge.mixDef.add;
        Crone.server.sync;

        bus = Bus.audio(Crone.server,2);
        group = Group.tail(context.xg);
        mix = Synth.tail(group,\hingeMix,[\in,bus.index,\out,context.out_b]);
        voices = Array.fill(5,{ |i|
            var pan = if(i == 4, { 0 }, { (i-1.5)*0.31 });
            Synth.before(mix,\hingeVoice,[\out,bus.index,\pan,pan])
        });
        this.addCommand("hingeMix","ff",{ |m|
            mix.set(\level,m[1],\space,m[2]);
        });
        this.addCommand("bend","ifffff",{ |m|
            voices[m[1].asInteger-1].set(\hz,m[2],\amp,m[3],\glide,m[4],
                \drift,m[5],\warmth,m[6]);
        });
        this.addCommand("melody","fffff",{ |m|
            voices[4].set(\hz,m[1],\amp,m[2],\glide,m[3],
                \drift,m[4],\warmth,m[5]);
        });
    }

    free {
        group.freeAll;
        group.free;
        bus.free;
    }
}
