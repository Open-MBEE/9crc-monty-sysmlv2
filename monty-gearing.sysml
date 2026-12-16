package rock {
    private import ScalarValues::Real;
    private import SI::second;

    // TrigFunctions::pi has no value in the standard library, so the evaluator cannot use it
    attribute pi defined by Real = 3.14159;

    part def TransmissionStage {
        part inputGear defined by Gear {
            attribute redefines toothCount;
        }
        part outputGear defined by Gear {
            attribute redefines toothCount;
        }
        attribute gearRatio defined by Real = outputGear.toothCount / inputGear.toothCount;
    }
    part def Gear {
        attribute toothCount;
    }
    part def AxleAssembly {
        attribute overallRatio defined by Real = transmission.transmissionRatio * portaKnuckle.transmissionStage.gearRatio;
        part housing;
        part transmission {
            part primaryTransmissionStage defined by TransmissionStage {
                part redefines inputGear {
                    attribute redefines toothCount = 14;
                }
                part redefines outputGear {
                    attribute redefines toothCount = 38;
                }
            }
            part secondaryTransmissionStage defined by TransmissionStage {
                part redefines inputGear {
                    attribute redefines toothCount = 15;
                }
                part redefines outputGear {
                    attribute redefines toothCount = 46;
                }
            }
            part thirdTransmissionStage defined by TransmissionStage {
                part redefines inputGear {
                    attribute redefines toothCount = 15;
                }
                part redefines outputGear {
                    attribute redefines toothCount = 45;
                }
            }
            attribute transmissionRatio defined by $::ScalarValues::Real = primaryTransmissionStage.gearRatio * secondaryTransmissionStage.gearRatio * thirdTransmissionStage.gearRatio;
        }

        part portaKnuckle {
            attribute side;
            part transmissionStage defined by TransmissionStage {
                part redefines inputGear {
                    attribute redefines toothCount = 15;
                }
                part redefines outputGear {
                    attribute redefines toothCount = 37;
                }
            }
        }
        part leftportaKnuckle subsets portaKnuckle {
            attribute redefines side = "driver";
        }
        part rightportaKnuckle subsets portaKnuckle {
            attribute redefines side = "driver";
        }

        ref part wheels defined by Wheel[2];
        part motor[1] {
            attribute maxRPM defined by ISQSpaceTime::AngularFrequencyValue = (30000 / 60) [second ^ -1];
        }
    }

    part def Wheel {
        attribute diameter defined by ISQ::LengthValue;
        attribute circumference defined by ISQ::LengthValue = diameter * pi;
    }

    part def Crawler {
        part frontAxel defined by AxleAssembly {
            part redefines wheels subsets Crawler::wheels;
        }
        part rearAxel defined by AxleAssembly {
            part redefines wheels subsets Crawler::wheels;
        }
        // single-valued wheel size: a chain through wheels[4] / frontAxel.wheels[2]
        // is a collection and evaluates to <indeterminate>, so bind every wheel to this
        attribute wheelDiameter defined by ISQ::LengthValue = 4.75 [USCustomaryUnits::inch];
        part wheels defined by Wheel[4] {
            attribute redefines diameter = wheelDiameter;
        }
        attribute axleSpeed defined by ISQ::SpeedValue = frontAxel.motor.maxRPM / frontAxel.overallRatio * wheelDiameter * rock::pi;
    }
}

package requirements {
    private import USCustomaryUnits::mph;
    private import rock::AxleAssembly::**;
    private import ScalarValues::Real;
    private import rock::Crawler;
    requirement <'REQ-SPD-001'> speedLimits {
        doc /*The vehicle shall be able to achieve a maximum speed between [minimalAchiveableTopSpeed] and [maximalPermittedTopSpeed]"*/
        subject vehicle defined by Crawler;

        attribute minimalAchiveableTopSpeed defined by ISQ::SpeedValue = 5 [mph];
        attribute maximalPermittedTopSpeed defined by ISQ::SpeedValue = 20 [mph];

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
        subject axleAssemblySubject defined by AxleAssembly;

        attribute minGearRatio defined by Real = 60;
        attribute maxGearRatio defined by Real = 100;
        assert constraint {
          minGearRatio <= maxGearRatio
        }
        require constraint {
            axleAssemblySubject.overallRatio > minGearRatio and axleAssemblySubject.overallRatio < maxGearRatio
        }
    }

    // Concrete context usages for evaluating the requirements.
    part crawler defined by Crawler;

    assert satisfy speedLimits by crawler;
    assert satisfy gearRatioLimit by crawler.frontAxel;
}
