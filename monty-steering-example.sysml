package MontySteeringExample {
    private import ScalarValues::*;

    // 1. Definitions (Types)
    port def TorquePort {
        out attribute torqueNm : Real;
    }

    part def SteeringServo {
        attribute maxTorqueNm : Real;
        port shaftOut : TorquePort;
    }

    part def AxleSteering {
        part servo : SteeringServo {
            :>> maxTorqueNm = 2.5;
        }
    }

    // 2. Requirement
    requirement def MinSteeringTorqueReq {
        subject servo : SteeringServo;
        require constraint { servo.maxTorqueNm >= 2.0 }
    }
}
