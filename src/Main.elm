module Main exposing (main)

import Browser
import Components.AvPlayVideo
import Html exposing (..)
import Html.Attributes as Attr exposing (..)
import Process
import Task
import Tizen.RemoteControl as RemoteControl



-- PROGRAM


main =
    Browser.document
        { init = init
        , update = update
        , view = view
        , subscriptions = subscriptions
        }



-- MODEL


type alias Model =
    { video : Maybe Components.AvPlayVideo.VideoStatus
    , isPlaying : Bool
    , isWithinThreeSecondsOfLastAction : Bool
    , actionId : Int
    }


init : () -> ( Model, Cmd Msg )
init _ =
    ( { video = Nothing
      , isPlaying = False
      , actionId = 0
      , isWithinThreeSecondsOfLastAction = False
      }
    , Cmd.none
    )



-- UPDATE


type Msg
    = VideoStatusChanged Components.AvPlayVideo.VideoStatus
    | RemoteButtonPressed RemoteControl.Key
    | ClearTimer ActionId


type alias ActionId =
    -- I increment a number on each action so if my timer goes off
    -- i know if this was the most recent action
    Int


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        VideoStatusChanged status ->
            ( { model | video = Just status }
            , Cmd.none
            )

        -- RemoteButtonPressed RemoteControl.Play ->
        --     ( { model | isPlaying = True }
        --     , Cmd.none
        --     )
        -- RemoteButtonPressed RemoteControl.Pause ->
        --     ( { model | isPlaying = False }
        --     , Cmd.none
        --     )
        RemoteButtonPressed RemoteControl.Select ->
            ( { model
                | isPlaying = not model.isPlaying
                , actionId = model.actionId + 1
                , isWithinThreeSecondsOfLastAction = True
              }
            , Process.sleep 3000
                |> Task.perform (\_ -> ClearTimer (model.actionId + 1))
            )

        ClearTimer actionId ->
            if actionId == model.actionId then
                ( { model | isWithinThreeSecondsOfLastAction = False }
                , Cmd.none
                )

            else
                ( model, Cmd.none )

        RemoteButtonPressed _ ->
            ( model
            , Cmd.none
            )


subscriptions : Model -> Sub Msg
subscriptions model =
    RemoteControl.subscriptions RemoteButtonPressed



-- VIEW


view : Model -> Browser.Document Msg
view model =
    { title = "MooBoo TV"
    , body =
        List.concat
            [ [ Components.AvPlayVideo.view
                    [ Components.AvPlayVideo.path "/dvds/DoctorWho/series_2_disc_1_Title3.mp4"
                    , Components.AvPlayVideo.onStatusChange VideoStatusChanged
                    , Components.AvPlayVideo.playing model.isPlaying
                    ]
              ]
            , [ div
                    [ style "position" "fixed"
                    , style "z-index" "2"
                    , style "bottom" "10vh"
                    , style "left" "50%"
                    , style "transform" "translateX(-50%)"
                    , style "font-size" "1vw"
                    ]
                    (case model.video of
                        Just (Components.AvPlayVideo.Success _) ->
                            [ if model.isPlaying then
                                if model.isWithinThreeSecondsOfLastAction then
                                    text "▶️"

                                else
                                    text ""

                              else
                                text "⏸️"
                            ]

                        _ ->
                            [ text (Debug.toString model.video) ]
                    )
              ]
            ]
    }
