package rock {
    private import ScalarValues::Real;
    private import SI::second;

    // TrigFunctions::pi has no value in the standard library, so the evaluator cannot use it
    attribute pi : Real = 3.14159;

    part def TransmissionStage {
        part inputGear : Gear {
            attribute :>> toothCount;
        }
        part outputGear : Gear {
            attribute :>> toothCount;
        }
        attribute gearRatio : Real = outputGear.toothCount / inputGear.toothCount;
    }
    part def Gear {
        attribute toothCount;
    }
    part def AxleAssembly {
        attribute overallRatio : Real = transmission.transmissionRatio * portaKnuckle.transmissionStage.gearRatio;
        part housing;
        part transmission {
            part primaryTransmissionStage : TransmissionStage {
                part :>> inputGear {
                    attribute :>> toothCount = 14;
                }
                part :>> outputGear {
                    attribute :>> toothCount = 38;
                }
            }
            part secondaryTransmissionStage : TransmissionStage {
                part :>> inputGear {
                    attribute :>> toothCount = 15;
                }
                part :>> outputGear {
                    attribute :>> toothCount = 46;
                }
            }
            part thirdTransmissionStage : TransmissionStage {
                part :>> inputGear {
                    attribute :>> toothCount = 15;
                }
                part :>> outputGear {
                    attribute :>> toothCount = 45;
                }
            }
            attribute transmissionRatio : $::ScalarValues::Real = primaryTransmissionStage.gearRatio * secondaryTransmissionStage.gearRatio * thirdTransmissionStage.gearRatio;
        }

        part portaKnuckle {
            attribute side;
            part transmissionStage : TransmissionStage {
                part :>> inputGear {
                    attribute :>> toothCount = 15;
                }
                part :>> outputGear {
                    attribute :>> toothCount = 37;
                }
            }
        }
        part leftportaKnuckle :> portaKnuckle {
            attribute :>> side = "driver";
        }
        part rightportaKnuckle :> portaKnuckle {
            attribute :>> side = "driver";
        }

        ref part wheels : Wheel[2];
        part motor[1] {
            attribute maxRPM : ISQSpaceTime::AngularFrequencyValue = (30000 / 60) [second ^ -1];
        }
    }

    part def Wheel {
        attribute diameter : ISQ::LengthValue;
        attribute circumference : ISQ::LengthValue = diameter * pi;
    }

    part def Crawler {
        part frontAxel : AxleAssembly {
            part :>> wheels :> Crawler::wheels;
        }
        part rearAxel : AxleAssembly {
            part :>> wheels :> Crawler::wheels;
        }
        // single-valued wheel size: a chain through wheels[4] / frontAxel.wheels[2]
        // is a collection and evaluates to <indeterminate>, so bind every wheel to this
        attribute wheelDiameter : ISQ::LengthValue = 4.75 [USCustomaryUnits::inch];
        part wheels : Wheel[4] {
            attribute :>> diameter = wheelDiameter;
        }
        attribute axleSpeed : ISQ::SpeedValue = frontAxel.motor.maxRPM / frontAxel.overallRatio * wheelDiameter * rock::pi;
    }
}

package requirements {
    private import USCustomaryUnits::mph;
    private import rock::AxleAssembly::**;
    private import ScalarValues::Real;
    private import rock::Crawler;
    requirement <'REQ-SPD-001'> speedLimits {
        doc /*The vehicle shall be able to achieve a maximum speed between [minimalAchiveableTopSpeed] and [maximalPermittedTopSpeed]"*/
        subject vehicle : Crawler = crawler;

        attribute minimalAchiveableTopSpeed : ISQ::SpeedValue = 10 [mph];
        attribute maximalPermittedTopSpeed : ISQ::SpeedValue = 20 [mph];

        assert constraint {
            minimalAchiveableTopSpeed <= maximalPermittedTopSpeed
        }

        require constraint vehicleTopSpeed {
            vehicle.axleSpeed > minimalAchiveableTopSpeed and vehicle.axleSpeed < maximalPermittedTopSpeed
        }
    }
    requirement <'REQ-SPD-002'> gearRatioLimit {
        doc /*The axle assembly shall have a gear ratio between [minGearRatio] and [maxGearRatio] */
        comment clarify /* Why this requirement? Could it be the actual
          requirement is to enable a certain max torque at the wheels? */
        subject axleAssemblySubject : AxleAssembly = crawler.frontAxel;

        attribute minGearRatio : Real = 60;
        attribute maxGearRatio : Real = 100;
        assert constraint {
          minGearRatio <= maxGearRatio
        }
        require constraint {
            axleAssemblySubject.overallRatio > minGearRatio and axleAssemblySubject.overallRatio < maxGearRatio
        }
    }

    // Concrete context binding the requirement subjects so the
    // requirements can actually be evaluated.
    part crawler : Crawler;

    assert satisfy speedLimits by crawler;
    assert satisfy gearRatioLimit by crawler.frontAxel;
}
