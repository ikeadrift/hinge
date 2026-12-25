// Four chord voices and an independent melody share a stereo room.
Engine_Hinge : CroneEngine {
    var group, bus, mix, voices;

    *new { arg context, doneCallback;
        ^super.new(context, doneCallback)
    }

    *hingeDef {
        ^SynthDef(\hingeVoice, { |out=0, hz=220, pan=0, amp=0, glide=0.085,
            drift=0.35, warmth=0.56, organ=1, foundation=0.62, upper=0.5|
            var level = LagUD.kr(amp,0.068,0.18);
            var note = hz.clip(24,6000).cpsmidi;
            var base = note.lag(glide.max(0.004)).midicps;
            var air = LFNoise2.kr(0.75) * drift.lag(0.12);
            var f = base * (1 + (air*0.006));
            var wave = VarSaw.ar(f,0,SinOsc.kr(0.21,pan*3,0.11,0.39)) * 0.57;
            var bright = warmth.lag(0.08);
            var cutoff = (f*(1.7+(bright*8.5))).clip(180,9800);
            var blend = organ.lag(0.06);
            var bass = foundation.lag(0.1);
            var stops = upper.lag(0.1);
            var gate = amp > 0;
            var onset = HPZ1.kr(gate).max(0);
            var move = (HPZ1.kr(note).abs > 0.85) * gate;
            var attack = Trig1.kr(onset.max(move),0.065);
            var chiff = Decay2.kr(HPZ1.kr(attack).max(0),0.008,0.115);
            var pitch = note.lag(Select.kr(Trig1.kr(onset,0.012),[glide.max(0.004),0.002])).midicps;
            var weight = ((67-note)/33).clip(0,1).lag(0.055);
            var pressure = LFNoise2.kr(1.8) * 0.006;
            var pipe = pitch * (1+(air*0.0019)+(pressure*0.018)-(chiff*0.007));
            var scale = 1+(weight*1.65);
            var mouth = LagUD.kr(amp,scale*0.135,scale*0.17);
            var foot = LagUD.kr(amp,scale*0.34,scale*0.29);
            var treble = LagUD.kr(amp,scale*0.086,scale*0.13);
            var celeste = LagUD.kr(amp,scale*0.28,scale*0.24);
            var open = pipe*(1.0004+(pan*0.00075));
            var flute = pipe*(1.9986+(pan*0.0012));
            var string = pipe*(1+((0.0016+(drift.lag(0.15)*0.008))*((400/pipe).sqrt.clip(0.44,1.35))));
            var partial = { |freq,phase|
                SinOsc.ar(freq.min(18500),phase) * ((18000-freq)/4200).clip(0,1)
            };
            var sub, stopped, principal, octave, mixture, choir, wind, body, sides, synth;
            // Subbass and stopped flute. The long stopped pipes fill last.
            sub = SinOsc.ar(pipe*0.5,0.16) + (SinOsc.ar(pipe*1.5,1.23)*0.19)
                + (partial.value(pipe*2.5,0.47)*0.033);
            sub = sub * foot * bass * (0.82+(weight*0.38)) * ((pipe-30)/56).clip(0,1);
            stopped = SinOsc.ar(pipe,0.19) + (partial.value(pipe*3,1.16)*(0.19+(weight*0.09)))
                + (partial.value(pipe*5,0.83)*0.042);
            // Open diapason with a voiced, progressively darker top octave.
            principal = SinOsc.ar(open,0.08) + (partial.value(open*2,0.6)*0.41)
                + (partial.value(open*3,1.52)*0.26) + (partial.value(open*4,0.31)*0.135)
                + (partial.value(open*5,1.97)*0.078) + (partial.value(open*7,0.53)*0.038);
            principal = principal * (0.40+(bright*0.24));
            // 4-foot chimney flute, twelfth and fifteenth. Keep the mixture
            // subordinate to the 8-foot pitches as a voicing climbs.
            octave = partial.value(flute,0.43) + (partial.value(flute*3,1.73)*0.24)
                + (partial.value(flute*5,0.29)*0.055);
            mixture = (partial.value(open*2.997,0.41)*0.22)
                + (partial.value(pipe*4.004,1.22)*0.31)
                + (partial.value(pipe*5.994,0.23)*0.104)
                + (partial.value(pipe*8.008,2.07)*0.076);
            mixture = ((octave*0.60) + (mixture*(bright+0.42))) * stops * treble
                * ((2250-pipe)/1650).clip(0.14,1);
            // A quiet, separately tuned rank beats slowly across the stereo field.
            choir = SinOsc.ar(string,0.53) + (partial.value(string*2,0.13)*0.53)
                + (partial.value(string*3,1.36)*0.19) + (partial.value(string*4,2.32)*0.106);
            choir = choir * celeste * (0.104+(stops*0.10));
            wind = BPF.ar(PinkNoise.ar,(pipe*4.6).clip(640,5200),0.48)
                * ((chiff*0.39)+(mouth*0.033));
            wind = wind + (partial.value(pipe*2.98,0.1)*chiff*0.082);
            body = (stopped*0.36) + principal;
            body = (body*mouth*(1-(chiff*0.14))) + sub + mixture + wind;
            body = body * (1+pressure) * (0.97-(bass*0.08)-(stops*0.10));
            sides = Pan2.ar(body,pan*1.21) + Pan2.ar(choir,0.18-pan);
            wave = wave + (Saw.ar(f*(1.0007+(drift*0.004))) * 0.26) + (SinOsc.ar(f) * 0.54);
            synth = Pan2.ar((LPF.ar(wave,cutoff) * 1.24).tanh * level,pan);
            Out.ar(out,LeakDC.ar(LinXFade2.ar(synth,sides,blend*2-1))*0.21)
        })
    }

    *mixDef {
        ^SynthDef(\hingeMix, { |in=0, out=0, level=0.7, space=0.22, church=1|
            var dry = In.ar(in,2);
            var hall = church.lag(0.12);
            var size = space.lag(0.12).clip(0,1);
            var send = HPF.ar(dry*hall,82);
            var near = DelayN.ar(send,0.048,[0.021,0.032])
                + (DelayN.ar(send.reverse,0.060,[0.049,0.041])*0.72);
            var feed = AllpassN.ar(near,0.024,[0.0131,0.0197],0.070);
            var times = #[0.0419,0.0533,0.0617,0.0749,0.0821,0.0937,0.1087,0.1249];
            var paths = LocalIn.ar(8);
            var damp = (paths*0.38) + (LPF.ar(paths,3850)*0.62);
            var scatter = damp-(Mix(damp)*0.25);
            var tail = 3.7+(size*4.7);
            var returns = times.collect { |t,i|
                var decay = (t * -6.90776 / tail).exp;
                var x = (scatter[i]*decay) + (feed[i%2]*#[0.36,0.33,-0.32,0.34,0.32,-0.35,0.37,0.35][i]);
                DelayN.ar(x,t,t-ControlDur.ir)
            };
            var late = [paths[0]-paths[3]+paths[4]-paths[7],paths[1]+paths[2]-paths[5]-paths[6]];
            var wet = (near*0.36) + (AllpassN.ar(late,0.012,[0.0071,0.0113],0.049)*0.60);
            var pipes = (dry*(1-(size*0.64))) + (wet*size.sqrt*1.12);
            var room = FreeVerb2.ar(dry[0],dry[1],size*0.65,0.77,0.48);
            var sig = LinXFade2.ar(room,pipes,hall*2-1);
            LocalOut.ar(returns);
            Out.ar(out,Limiter.ar(LeakDC.ar(sig)*level.lag(0.025),0.87,0.006))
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
        this.addCommand("hingePipes","fff",{ |m|
            if(voices.notNil and: { voices.size == 5 }, {
                mix.set(\church,m[1]);
                voices.do { |voice| voice.set(\organ,m[1],\foundation,m[2],\upper,m[3]) }
            });
        });
    }

    free {
        group.freeAll;
        group.free;
        bus.free;
    }
}
