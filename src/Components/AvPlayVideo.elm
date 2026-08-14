module Components.AvPlayVideo exposing
    ( Attribute
    , LoadingPhase(..)
    , PlayState(..)
    , Problem(..)
    , VideoStatus(..)
    , onStatusChange
    , path
    , playing
    , view
    )

import Html exposing (Html, node)
import Html.Attributes as Attr
import Html.Events exposing (on)
import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode



-- --- The Type System Matches Your Architecture ---


type VideoStatus
    = Loading LoadingPhase
    | Success PlayState
    | Failure Problem


type LoadingPhase
    = Connecting
    | Buffering


type PlayState
    = Playing
    | Paused


type Problem
    = PreparationFailed String
    | PlayerError String
    | UnexpectedCrash String



-- --- Decoders for Turning Custom Event JSON into Elm Types ---


decodeLoading : Decoder LoadingPhase
decodeLoading =
    Decode.field "type" Decode.string
        |> Decode.andThen
            (\t ->
                case t of
                    "Connecting" ->
                        Decode.succeed Connecting

                    "Buffering" ->
                        Decode.succeed Buffering

                    _ ->
                        Decode.fail ("Unknown loading phase: " ++ t)
            )


decodePlayState : Decoder PlayState
decodePlayState =
    Decode.field "type" Decode.string
        |> Decode.andThen
            (\t ->
                case t of
                    "Playing" ->
                        Decode.succeed Playing

                    "Paused" ->
                        Decode.succeed Paused

                    _ ->
                        Decode.fail ("Unknown play state: " ++ t)
            )


decodeProblem : Decoder Problem
decodeProblem =
    Decode.field "type" Decode.string
        |> Decode.andThen
            (\t ->
                case t of
                    "PreparationFailed" ->
                        Decode.map PreparationFailed (Decode.field "value" Decode.string)

                    "PlayerError" ->
                        Decode.map PlayerError (Decode.field "value" Decode.string)

                    "UnexpectedCrash" ->
                        Decode.map UnexpectedCrash (Decode.field "value" Decode.string)

                    _ ->
                        Decode.fail ("Unknown problem type: " ++ t)
            )


statusDecoder : Decoder VideoStatus
statusDecoder =
    Decode.field "type" Decode.string
        |> Decode.andThen
            (\t ->
                case t of
                    "Loading" ->
                        Decode.map Loading (Decode.field "value" decodeLoading)

                    "Success" ->
                        Decode.map Success (Decode.field "value" decodePlayState)

                    "Failure" ->
                        Decode.map Failure (Decode.field "value" decodeProblem)

                    _ ->
                        Decode.fail ("Unknown status type: " ++ t)
            )



-- This navigates standard Web Component wrappers where custom payloads sit inside target.detail


eventDecoder : Decoder VideoStatus
eventDecoder =
    Decode.at [ "detail" ] statusDecoder



-- --- Public Configuration Attributes ---


type alias Attribute msg =
    Html.Attribute msg


path : String -> Attribute msg
path url =
    Attr.property "avplay.path" (Encode.string url)


playing : Bool -> Attribute msg
playing isPlaying =
    Attr.property "avplay.playing" (Encode.bool isPlaying)


onStatusChange : (VideoStatus -> msg) -> Attribute msg
onStatusChange tagger =
    on "avplaystatuschange" (Decode.map tagger eventDecoder)



-- --- The Component View Frame ---


view : List (Attribute msg) -> Html msg
view attributes =
    node "avplay-video" attributes []
