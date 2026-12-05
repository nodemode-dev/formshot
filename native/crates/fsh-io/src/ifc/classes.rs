const NAMES: &[&str] = &[
    "IfcActuator", "IfcAirTerminal", "IfcAirTerminalBox", "IfcAirToAirHeatRecovery", "IfcAlarm", "IfcAlignment",
    "IfcAnnotation", "IfcAudioVisualAppliance", "IfcBeam", "IfcBeamStandardCase", "IfcBearing", "IfcBoiler",
    "IfcBridge", "IfcBridgePart", "IfcBuilding", "IfcBuildingElementPart", "IfcBuildingElementProxy",
    "IfcBuildingStorey", "IfcBuiltElement", "IfcBurner", "IfcCableCarrierFitting", "IfcCableCarrierSegment",
    "IfcCableFitting", "IfcCableSegment", "IfcCaissonFoundation", "IfcChiller", "IfcChimney", "IfcCivilElement",
    "IfcCoil", "IfcColumn", "IfcColumnStandardCase", "IfcCommunicationsAppliance", "IfcCompressor", "IfcCondenser",
    "IfcController", "IfcCooledBeam", "IfcCoolingTower", "IfcCourse", "IfcCovering", "IfcCurtainWall", "IfcDamper",
    "IfcDeepFoundation", "IfcDiscreteAccessory", "IfcDistributionChamberElement", "IfcDistributionControlElement",
    "IfcDistributionElement", "IfcDistributionFlowElement", "IfcDistributionPort", "IfcDoor", "IfcDoorStandardCase",
    "IfcDuctFitting", "IfcDuctSegment", "IfcDuctSilencer", "IfcEarthworksCut", "IfcEarthworksElement",
    "IfcEarthworksFill", "IfcElectricAppliance", "IfcElectricDistributionBoard", "IfcElectricFlowStorageDevice",
    "IfcElectricFlowTreatmentDevice", "IfcElectricGenerator", "IfcElectricMotor", "IfcElectricTimeControl",
    "IfcElementAssembly", "IfcElementComponent", "IfcEnergyConversionDevice", "IfcEngine", "IfcEvaporativeCooler",
    "IfcEvaporator", "IfcExternalSpatialElement", "IfcFacility", "IfcFacilityPart", "IfcFan", "IfcFastener",
    "IfcFilter", "IfcFireSuppressionTerminal", "IfcFlowController", "IfcFlowFitting", "IfcFlowInstrument",
    "IfcFlowMeter", "IfcFlowMovingDevice", "IfcFlowSegment", "IfcFlowStorageDevice", "IfcFlowTerminal",
    "IfcFlowTreatmentDevice", "IfcFooting", "IfcFurnishingElement", "IfcFurniture", "IfcGeographicElement",
    "IfcGrid", "IfcHeatExchanger", "IfcHumidifier", "IfcImpactProtectionDevice", "IfcInterceptor", "IfcJunctionBox",
    "IfcKerb", "IfcLamp", "IfcLightFixture", "IfcLinearElement", "IfcMarineFacility", "IfcMechanicalFastener",
    "IfcMedicalDevice", "IfcMember", "IfcMemberStandardCase", "IfcMobileTelecommunicationsAppliance",
    "IfcMooringDevice", "IfcMotorConnection", "IfcNavigationElement", "IfcOpeningElement", "IfcOpeningStandardCase",
    "IfcOutlet", "IfcPavement", "IfcPile", "IfcPipeFitting", "IfcPipeSegment", "IfcPlate", "IfcPlateStandardCase",
    "IfcProject", "IfcProtectiveDevice", "IfcProtectiveDeviceTrippingUnit", "IfcProxy", "IfcPump", "IfcRail",
    "IfcRailing", "IfcRailway", "IfcRailwayPart", "IfcRamp", "IfcRampFlight", "IfcReinforcedSoil",
    "IfcReinforcingBar", "IfcReinforcingMesh", "IfcRoad", "IfcRoadPart", "IfcRoof", "IfcSanitaryTerminal",
    "IfcSensor", "IfcShadingDevice", "IfcSign", "IfcSignal", "IfcSite", "IfcSlab", "IfcSlabElementedCase",
    "IfcSlabStandardCase", "IfcSolarDevice", "IfcSpace", "IfcSpaceHeater", "IfcSpatialZone", "IfcStackTerminal",
    "IfcStair", "IfcStairFlight", "IfcSurfaceFeature", "IfcSwitchingDevice", "IfcSystemFurnitureElement", "IfcTank",
    "IfcTendon", "IfcTendonAnchor", "IfcTendonConduit", "IfcTrackElement", "IfcTransformer", "IfcTransportElement",
    "IfcTransportationDevice", "IfcTubeBundle", "IfcUnitaryControlElement", "IfcUnitaryEquipment", "IfcValve",
    "IfcVehicle", "IfcVibrationDamper", "IfcVibrationIsolator", "IfcVirtualElement", "IfcVoidingFeature", "IfcWall",
    "IfcWallElementedCase", "IfcWallStandardCase", "IfcWasteTerminal", "IfcWindow", "IfcWindowStandardCase",
    "IfcExtrudedAreaSolid", "IfcFacetedBrep", "IfcAdvancedBrep", "IfcAdvancedBrepWithVoids", "IfcSectionedSolid",
    "IfcSectionedSolidHorizontal", "IfcSectionedSpine", "IfcSurfaceCurveSweptAreaSolid",
    "IfcFixedReferenceSweptAreaSolid", "IfcDirectrixCurveSweptAreaSolid", "IfcSphere", "IfcRightCircularCone",
    "IfcRectangularPyramid", "IfcBSplineSurfaceWithKnots", "IfcRationalBSplineSurfaceWithKnots",
    "IfcBSplineCurveWithKnots", "IfcRationalBSplineCurveWithKnots", "IfcEdgeLoop", "IfcGradientCurve",
    "IfcSegmentedReferenceCurve", "IfcOffsetCurveByDistances", "IfcClothoid", "IfcAsymmetricIShapeProfileDef",
    "IfcTrapeziumProfileDef", "IfcOpenCrossProfileDef", "IfcMirroredProfileDef", "IfcTessellatedFaceSet",
];

/// The schema's spelling of an upper-case entity name ("IFCWALLSTANDARDCASE" to "IfcWallStandardCase").
pub(crate) fn display(upper: &[u8]) -> String {
    if let Some(n) = NAMES.iter().find(|n| n.as_bytes().eq_ignore_ascii_case(upper)) {
        return (*n).to_string();
    }
    for suffix in [&b"TYPE"[..], b"STYLE"] {
        if let Some(stem) = upper.strip_suffix(suffix) {
            if let Some(n) = NAMES.iter().find(|n| n.as_bytes().eq_ignore_ascii_case(stem)) {
                let s = String::from_utf8_lossy(suffix);
                return format!("{n}{}{}", &s[..1], s[1..].to_ascii_lowercase());
            }
        }
    }
    let s = String::from_utf8_lossy(upper);
    if s.len() > 3 && s[..3].eq_ignore_ascii_case("IFC") {
        let rest = &s[3..];
        let mut c = rest.chars();
        match c.next() {
            Some(f) => format!("Ifc{}{}", f.to_ascii_uppercase(), c.as_str().to_ascii_lowercase()),
            None => "Ifc".into(),
        }
    } else {
        s.into_owned()
    }
}

/// FormShot's own look for an element class without a style: label, sRGB colour, opacity, metalness, roughness.
pub(crate) fn class_look(upper: &[u8]) -> (&'static str, [f32; 3], f32, f32, f32) {
    let s = std::str::from_utf8(upper).unwrap_or("");
    let has = |w: &str| s.contains(w);
    if has("WINDOW") {
        return ("Window", [0.60, 0.74, 0.82], 0.35, 0.0, 0.05);
    }
    if has("PLATE") {
        return ("Panel", [0.62, 0.74, 0.80], 0.45, 0.0, 0.1);
    }
    if has("CURTAINWALL") {
        return ("Curtain wall", [0.60, 0.74, 0.82], 0.45, 0.0, 0.1);
    }
    if has("DOOR") {
        return ("Door", [0.55, 0.38, 0.22], 1.0, 0.0, 0.55);
    }
    if has("WALL") {
        return ("Wall", [0.86, 0.86, 0.84], 1.0, 0.0, 0.8);
    }
    if has("SLAB") || has("PAVEMENT") || has("COURSE") {
        return ("Slab", [0.62, 0.62, 0.62], 1.0, 0.0, 0.85);
    }
    if has("ROOF") || has("CHIMNEY") {
        return ("Roof", [0.50, 0.36, 0.32], 1.0, 0.0, 0.75);
    }
    if has("COLUMN") || has("BEAM") || has("FOOTING") || has("PILE") || has("FOUNDATION") || has("BEARING") {
        return ("Structure", [0.72, 0.71, 0.68], 1.0, 0.0, 0.8);
    }
    if has("MEMBER") || has("RAILING") || has("FASTENER") || has("REINFORCING") || has("TENDON") || has("RAIL") {
        return ("Metal", [0.45, 0.46, 0.48], 1.0, 0.8, 0.45);
    }
    if has("STAIR") || has("RAMP") || has("KERB") {
        return ("Stair", [0.70, 0.70, 0.69], 1.0, 0.0, 0.8);
    }
    if has("COVERING") {
        return ("Covering", [0.90, 0.88, 0.84], 1.0, 0.0, 0.7);
    }
    if has("FURNI") {
        return ("Furniture", [0.62, 0.47, 0.32], 1.0, 0.0, 0.6);
    }
    if has("SPACE") || has("ZONE") {
        return ("Space", [0.60, 0.80, 0.62], 0.2, 0.0, 0.9);
    }
    if has("PIPE") || has("DUCT") || has("CABLE") || has("FLOW") || has("VALVE") || has("PUMP") || has("TANK") || has("FAN") {
        return ("Services", [0.55, 0.60, 0.66], 1.0, 0.6, 0.4);
    }
    if has("SANITARY") || has("LIGHT") || has("LAMP") || has("TERMINAL") || has("APPLIANCE") {
        return ("Fixture", [0.92, 0.92, 0.90], 1.0, 0.0, 0.3);
    }
    if has("SITE") || has("GEOGRAPHIC") || has("EARTHWORKS") || has("SOIL") {
        return ("Terrain", [0.46, 0.56, 0.36], 1.0, 0.0, 0.95);
    }
    if has("PROXY") {
        return ("Element", [0.76, 0.73, 0.66], 1.0, 0.0, 0.7);
    }
    ("Element", [0.78, 0.78, 0.78], 1.0, 0.0, 0.7)
}

/// Element classes read as voids or helpers, never drawn.
pub(crate) fn is_void(upper: &[u8]) -> bool {
    matches!(upper, b"IFCOPENINGELEMENT" | b"IFCOPENINGSTANDARDCASE" | b"IFCVOIDINGFEATURE" | b"IFCVIRTUALELEMENT")
}
